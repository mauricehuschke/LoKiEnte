'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {randomUUID} = require('node:crypto');
const {exportSession,userTurn,readApproved,workspaceGrants} = require('./ApprovedWeb.cjs');

async function main() {
    const [session,message,input]=process.argv.slice(2);
    const binary=process.env.LOKIENTE_ET_KILO;
    if (process.env.LOKIENTE_MANAGED_VSCODE !== '1' || process.env.LOKI_WORKFLOW_CHILD === '1' ||
        !path.isAbsolute(binary || '') || !/^msg_[a-zA-Z0-9]{1,80}$/.test(message))
        throw new Error('Use a primary chat in the managed LoKiEnte window.');
    const transcript=await exportSession(binary,session,process.cwd());
    const prompt=userTurn(transcript,session,message);
    const execution=randomUUID();
    const observe=event=>{
        // Only the E.T. runner supplies an audit destination. Normal chats do not retain URLs here.
        if (process.env.LOKIENTE_WEB_ET_AUDIT)
            fs.appendFileSync(process.env.LOKIENTE_WEB_ET_AUDIT,JSON.stringify({session,message,execution,...event})+'\n');
    };
    const result=await readApproved(prompt,JSON.parse(input),{observe,
        loadWorkspace:()=>workspaceGrants(path.dirname(__dirname),process.cwd())});
    process.stdout.write(JSON.stringify(result));
}
main().catch(error=>{process.stderr.write(error.message);process.exitCode=1;});
