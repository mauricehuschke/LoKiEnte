'use strict';
const dns = require('node:dns/promises');
const https = require('node:https');
const net = require('node:net');
const {createHash} = require('node:crypto');
const {execFile} = require('node:child_process');
const {promisify} = require('node:util');
const fs = require('node:fs/promises');
const path = require('node:path');
const {parseSettings} = require('./vscode-startup/acceptance-configuration.cjs');
const execute = promisify(execFile);

function pageURL(value) {
    if (typeof value !== 'string' || value.length > 2048 || !/^https:\/\/[!-~]+$/.test(value) ||
        /[\\#<>"]|%(?:0[0-9a-f]|1[0-9a-f]|7f)/i.test(value)) throw new Error('Use an exact HTTPS page URL.');
    const url = new URL(value);
    if (url.username || url.password || url.port || !/^(?:[a-z0-9](?:[a-z0-9-]*[a-z0-9])?\.)+[a-z]{2,63}$/.test(url.hostname) ||
        /\.(?:localhost|local|internal|onion|test|invalid|example|home\.arpa)$/.test(url.hostname) ||
        (url.href !== value && url.href !== value + '/') || url.href.endsWith('?')) {
        throw new Error('Use a canonical public HTTPS URL with no credentials, fragment or custom port.');
    }
    return url.href;
}

function grantedPages(prompt) {
    const pages = new Set();
    for (const line of prompt.split(/\r?\n/)) {
        if (!line.startsWith('WEB-ALLOW ')) break;
        if (pages.size >= 8) throw new Error('Use at most eight approved pages per prompt.');
        pages.add(pageURL(line.slice('WEB-ALLOW '.length)));
    }
    return pages;
}

// Only the launcher's external workspace file can grant persistent access.
// A repository's own .vscode/settings.json and .code-workspace files have no authority.
async function workspaceGrants(root, project) {
    const {managedPath, readJson, samePath, inside} = await import('./KiloWorkflowTools.mjs');
    root = await fs.realpath(root);
    if (!samePath(project, await fs.realpath(project)) || samePath(project, root) || inside(project, root)) return [];
    const index = await managedPath(root, path.join(root, 'workspaces.json'), {missing:true});
    let entries;
    try { entries = await readJson(index); }
    catch (error) { if (error.code === 'ENOENT') return []; throw error; }
    if (!Array.isArray(entries)) throw new Error('Invalid managed workspace index.');
    const matches = entries.filter(entry => typeof entry?.project === 'string' && path.isAbsolute(entry.project) && samePath(project, entry.project));
    if (!matches.length) return [];
    if (matches.length !== 1) throw new Error('Ambiguous managed workspace registration.');
    const file = matches[0].workspace;
    if (typeof file !== 'string' || !path.isAbsolute(file) || !inside(path.join(root, 'workspaces'), file) ||
        inside(project, file) || !file.endsWith('.code-workspace')) throw new Error('Invalid managed workspace path.');
    const workspace = await readJson(await managedPath(root, file), 1024 * 1024, parseSettings);
    const folder = workspace.folders?.[0]?.path;
    if (typeof folder !== 'string' || !folder || !samePath(path.resolve(path.dirname(file),folder), project))
        throw new Error('Workspace belongs to a different project.');
    const entriesToGrant = workspace.settings?.['lokiente.url.allow'];
    if (entriesToGrant === undefined) return [];
    if (!Array.isArray(entriesToGrant)) throw new Error('lokiente.url.allow must be a list of HTTPS URLs.');
    return [...new Set(entriesToGrant.map(value => {
        const href = pageURL(value);
        const url = new URL(href);
        if (href.includes('*') && href !== url.origin + '/*')
            throw new Error('Only an exact HTTPS URL or https://hostname/* is supported in lokiente.url.allow.');
        return href;
    }))];
}

function userTurn(transcript, session, message) {
    if (!transcript?.info || transcript.info.id !== session || transcript.info.parentID ||
        !Array.isArray(transcript.messages)) throw new Error('No current top-level Kilo session.');
    const turns = transcript.messages;
    const assistant = turns.at(-1)?.info;
    const parent = turns.findLast(m => m.info?.role === 'user');
    if (assistant?.role !== 'assistant' || assistant.id !== message || assistant.sessionID !== session ||
        !parent || assistant.parentID !== parent.info.id || parent.info.sessionID !== session || parent.info.summary === true)
        throw new Error('The active user turn could not be verified.');
    const parts = parent.parts.filter(p => p.type === 'text' && !p.synthetic && !p.ignored);
    if (parts.length !== 1 || parts[0].sessionID !== session || parts[0].messageID !== parent.info.id ||
        typeof parts[0].text !== 'string') throw new Error('One original user text is required.');
    return parts[0].text;
}

async function exportSession(binary, session, cwd, signal) {
    if (!/^ses_[a-zA-Z0-9]{1,80}$/.test(session)) throw new Error('Missing Kilo session identifier.');
    try {
        const {stdout} = await execute(binary, ['export',session], {cwd, signal, windowsHide:true, timeout:15000, maxBuffer:16*1024*1024});
        return JSON.parse(stdout);
    } catch { throw new Error('The current Kilo transcript is unavailable. Web access denied.'); }
}

const reserved = new net.BlockList();
for (const [prefix, bits] of [
    ['0.0.0.0',8],['10.0.0.0',8],['100.64.0.0',10],['127.0.0.0',8],['169.254.0.0',16],
    ['172.16.0.0',12],['192.0.0.0',24],['192.0.2.0',24],['192.88.99.0',24],['192.168.0.0',16],
    ['198.18.0.0',15],['198.51.100.0',24],['203.0.113.0',24],['224.0.0.0',4],['240.0.0.0',4]
]) reserved.addSubnet(prefix,bits,'ipv4');

async function fetchPage(url, signal, observe, {resolve=dns.resolve4, get=https.get}={}) {
    signal.throwIfAborted();
    const addresses = await resolve(url.hostname + '.');
    signal.throwIfAborted();
    if (!addresses.length || addresses.some(ip => net.isIP(ip) !== 4 || reserved.check(ip,'ipv4')))
        throw new Error('The page does not resolve exclusively to public IPv4 addresses.');
    // Connect to the checked numeric address. SNI, Host and certificate validation use the approved name.
    const options = {hostname:addresses[0], port:443, servername:url.hostname, path:url.pathname+url.search,
        agent:false, rejectUnauthorized:true, signal, headers:{Host:url.hostname, Accept:'text/html, text/plain', 'Accept-Encoding':'identity'}};
    observe({event:'request',url:url.href});
    return new Promise((ok,fail) => {
        const req = get(options,res => {
            const type = (res.headers['content-type'] || '').split(';')[0].trim().toLowerCase();
            if (res.statusCode !== 200 || !['text/html','text/plain'].includes(type) ||
                (res.headers['content-encoding'] && res.headers['content-encoding'] !== 'identity')) {
                observe({event:'response',url:url.href,status:res.statusCode});
                res.destroy(); fail(new Error('Page unavailable or unsupported (HTTP '+res.statusCode+'). Redirects are never followed.')); return;
            }
            const chunks = [];
            let size = 0;
            res.on('error',fail);
            res.on('data',chunk => {
                size += chunk.length;
                if (size > 512*1024) { res.destroy(new Error('Page exceeds 512 KiB.')); return; }
                chunks.push(chunk);
            });
            res.on('end',() => {
                const bytes=Buffer.concat(chunks);
                observe({event:'response',url:url.href,status:res.statusCode,bytes:bytes.length,sha256:createHash('sha256').update(bytes).digest('hex')});
                ok({text:bytes.toString('utf8'),type});
            });
        });
        req.on('error',fail);
    });
}

function pageText(page) {
    if (page.type === 'text/plain') return page.text;
    // Extract inert text. No DOM, script, stylesheet, frame or resource loader.
    const chunks = [], tags = /<!--[\s\S]*?(?:-->|$)|<\/?[a-zA-Z][^>]*(?:>|$)/g;
    let end=0;
    for (let tag; (tag=tags.exec(page.text));) {
        chunks.push(page.text.slice(end,tag.index),' ');
        const hidden=/^<(script|style)\b/i.exec(tag[0]);
        if (hidden) {
            const closing=new RegExp('</'+hidden[1]+'\\s*>','ig');
            closing.lastIndex=tags.lastIndex;
            tags.lastIndex=closing.exec(page.text) ? closing.lastIndex : page.text.length;
        }
        end=tags.lastIndex;
    }
    return (chunks.join('')+page.text.slice(end)).replace(/&(amp|lt|gt|quot|nbsp|#39);/g,
        (_,name)=>({amp:'&',lt:'<',gt:'>',quot:'"',nbsp:' ','#39':"'"}[name])).replace(/\s+/g,' ').trim();
}

async function readApproved(prompt, args, {signal=AbortSignal.timeout(12000), observe=()=>{}, transport=fetchPage,
    loadWorkspace=async()=>[]}={}) {
    const pages=grantedPages(prompt);
    if (!args || typeof args.url !== 'string' || Object.keys(args).some(k=>!['url','find'].includes(k)) ||
        (args.find !== undefined && (typeof args.find !== 'string' || args.find.length>160))) throw new Error('Invalid page request.');
    const source=pages.size?'prompt':'workspace';
    const grants=pages.size?pages:new Set(await loadWorkspace());
    if (args.url==='list' && !args.find) {
        observe({event:'policy',url:'list',source,allow:[...grants]});
        return {source,allow:[...grants]};
    }
    const href=pageURL(args.url);
    const url=new URL(href);
    if (!grants.has(href) && !(source==='workspace' && !url.search && grants.has(url.origin+'/*'))) {
        observe({event:'denied',url:href});
        throw new Error('URL not approved. Use a leading WEB-ALLOW line or edit lokiente.url.allow in Workspace Settings.');
    }
    const text=pageText(await transport(url,signal,event=>observe({...event,source})));
    const term=args.find?.trim();
    if (!term) return {source:href,text:text.slice(0,12000),truncated:text.length>12000};
    const matches=[];
    let offset=0;
    while (matches.length<12) {
        const i=text.indexOf(term,offset);
        if (i<0) break;
        matches.push(text.slice(Math.max(0,i-100),i+term.length+140));
        offset=i+term.length;
    }
    return {source:href,find:term,matches};
}

module.exports={pageURL,grantedPages,workspaceGrants,userTurn,exportSession,readApproved,fetchPage};
