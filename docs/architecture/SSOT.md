# LoKiEnte Browser-first — Single Source of Truth

[Deutsch](SSOT.de.md)

**Status:** Target specification; the browser architecture is not yet implemented or accepted on a target machine.  
**Scope:** Product vision, architecture, migration phases, and acceptance criteria for moving LoKiEnte to a local browser service.  
**As of:** December 9, 2026

This document is the binding basis for the browser migration. It describes the
target system, not the current implementation. Later changes to this SSOT must
record resolved open items and passed acceptance evidence. The existing desktop
workflow remains available during migration until the new interface satisfies
the defined criteria.

## 1. Vision

LoKiEnte starts a local server controlled by the signed-in user and opens its
management interface in a browser. Provisioning, project selection, system
status, settings, updates, diagnostics, and daily workflows are handled there.

LoKiEnte management and project work are two views of the same Studio:

- Management provisions the installation, reports readiness and diagnostics,
  and offers controlled actions for tools, models, and updates.
- Each project view opens its own Code OSS web workbench with Kilo Code. It
  occupies most of the available space.
- LoKiEnte navigation switches between management and projects. Multiple
  project workbenches can remain open and be selected independently.
- The browser is the user interface; VS Code as a separate desktop application
  is not part of the final startup flow.

The target is not a loose webpage placed in front of an editor. LoKiEnte remains
responsible for provisioning, the model router, verified Kilo configuration,
project management, acceptance, diagnostics, and updates. Code OSS supplies
the editable development workbench.

## 2. Confirmed product decisions

| Decision | Required direction |
|---|---|
| Browser access | Local to the provisioned computer only; bind to loopback by default, no LAN access |
| First start | A small PowerShell bootstrap starts the local management interface and opens the browser |
| Projects | Multiple simultaneously open projects, each with its own workbench session and LoKiEnte view |
| First implementation milestone | Browser service, management shell, and Code OSS/Kilo workbench per project |
| Transition | Keep the current desktop startup in parallel until browser operation and migration are accepted |
| Operating modes | Migrate Local, HybridRemote, and HybridClient together into the target architecture |

The existing meaning of these operating modes remains authoritative unless a
separately reviewed migration decision changes it. “Redesign” does not remove
local-model checks, hybrid bindings, project state, or security controls.

## 3. Product contract

1. Provisioning and management run in the browser, but authorized system
   operations execute only in the local backend.
2. The browser receives no general shell, unrestricted filesystem API, or
   model/router control secrets.
3. Code OSS is a local VSCodium/Code OSS web host. Kilo Code must be
   demonstrably running in its workbench for each project; a successful
   download or extension listing alone is insufficient.
4. Updates preserve project registrations, project paths, LoKiEnte tasks,
   workspace configuration, acceptance reports, router settings, and hybrid
   bindings.
5. Every project workbench has separate session and workspace state. A session
   must not accidentally inherit another project or installation's profile.
6. Local, HybridRemote, and HybridClient retain their model/device assignments.
   HybridClient must not fall back to local models.
7. Errors, skipped checks, and blocked checks remain visible; they are never
   reported as a successful start or PASS.
8. An update becomes active only after artifacts, configuration, and readiness
   are checked. A failed update leaves the previous working installation available.
9. Closing the browser does not silently terminate provisioning or project jobs.
   Graceful shutdown and restart have explicit states.
10. “Local only” is a network boundary, not complete protection from a malicious
    webpage or local process. API validation remains necessary.

## 4. User interface

### 4.1 Studio shell

The shell always provides LoKiEnte management and the open projects. Users can
switch between them without closing project windows. Returning to a project
leaves its workbench available.

The management view includes:

- Readiness overview with understandable state and last-check time.
- Project catalog with open, add, search, clone, and path repair.
- Provisioning and reprovisioning with progress, individual steps, causes, and
  safe retries.
- System and operating-mode settings, including Local/Hybrid role, model pool,
  indexing, and stored update policy.
- Tool/model inventory, version evidence, storage locations, and diagnostics.
- Update, repair, rollback, and controlled shutdown.

Hardware, path, token, operating-system, and device-pairing changes execute in
the local backend. The UI states exactly what an action changes, which files it
manages, and which confirmation is required.

### 4.2 Project views and parallel workbenches

Each open project appears as a separate LoKiEnte view. Code OSS/Kilo is its
primary work area. LoKiEnte navigation switches to management or another
project. One Code OSS process per open project is the preferred implementation,
provided target-machine and Kilo tests confirm resource use and process isolation.

Project sessions are independent:

- Unique session ID, loopback port, and Code OSS base path.
- Project-specific workspace and persistent user/workbench data.
- Connection token valid only for that session.
- No sharing of tokens or cookies across workbenches.
- Explicit state: starting, ready, stopped, or failed.
- Closing one project stops only its managed workbench.
- Stopping Studio terminates only workbenches started by that Studio instance,
  not arbitrary user VS Code processes.

Project registration and workbench data survive browser/server restarts. After
restart, the UI must not show a session as running if its process is gone.

### 4.3 Permissions and user actions

Kilo retains the LoKiEnte management, rules, model configuration, and tool
policies. Moving to Code OSS must not weaken the effective Kilo configuration.
Kilo acceptance, workflow tools, file search, router connectivity, and actual
extension registration are revalidated for the new workbench.

Opening a project does not authorize network transfer of its contents.
Existing web/workspace grants, E.T. checks, Kilo permissions, and approval
boundaries remain in force. Only the UI integration changes.

## 5. Target architecture

### 5.1 Separate runtime layers

| Layer | Responsibility |
|---|---|
| Bootstrap | Starts the installed application; remains small, verifiable, and startable with Windows PowerShell 5.1 |
| LoKiEnte control plane | Local browser app and API for status, projects, settings, provisioning jobs, diagnostics, and workbench sessions |
| Project workbench | VSCodium/Code OSS REH web server and Kilo extension per project, behind a controlled local connection |
| Model/tool runtime | Existing LoKiEnte router, LM Studio, indexing, Kilo CLI, and tool processes |
| Provisioner | Existing PowerShell setup modules, gradually callable through controlled backend actions |

TypeScript/Node.js with a locally built web UI is the preferred control-plane
model because Node is already part of the managed toolchain and LoKiGans
demonstrates local HTTP and Code OSS operation. This is an implementation
architecture decision, not a claim that such a package already exists in
LoKiEnte. Dependencies, runtime version, and production build must be pinned
and verified in the installation path. The model layer stays in existing
LoKiEnte modules; it is not duplicated in a new UI.

### 5.2 Bootstrap without a dependency cycle

Initial provisioning cannot depend on a web server that has not yet been
installed. The release bootstrap must therefore:

1. Check the installer checksum and start the existing Windows bootstrap.
2. Make the minimum server runtime and built control plane available from
   pinned, verified artifacts.
3. Start the local server and verify its readiness through authentication.
4. Open the browser at a local installation/setup view.
5. Submit provisioning steps to the backend as explicit jobs.

The browser does not execute PowerShell scripts. The backend starts only
allowlisted setup/maintenance actions with typed inputs, a recorded job ID, and
bounded permissions. During transition, the existing PowerShell installer
remains the secured bootstrap and fallback path.

### 5.3 Loopback, sessions, and iframe transport

The control-plane server binds only to `127.0.0.1` or loopback by default. It
validates Host and Origin headers, session state, CSRF protection, and allowed
HTTP methods. Cookies are host-only, HttpOnly, and SameSite-protected.
Unknown hosts, cross-origin writes, and stale/invalid sessions are rejected.

The workbench is embedded under a controlled LoKiEnte route. Workbench HTTP
and WebSocket upgrades are forwarded only to the matching Code OSS session.
Forwarding validates base path, session, and target host; generic proxy targets
are forbidden. Session tokens do not belong in referrers, logs, shared URLs, or
another project view. CSP, frame policy, and clipboard permissions are minimal.

Loopback alone is not a sufficient browser security control: DNS rebinding,
foreign webpages, and local processes must be considered in tests. This vision
does not open LAN or remote access. Remote access would be a separate product
and security decision.

## 6. Know-how from LoKiGans

The transferable engineering patterns below come from the local
`D:\Sources\LoKiGans` checkout, especially `server/code-oss.ts`,
`server/main.ts`, `ui/CodeOss.tsx`, `server/tool-setup.ts`,
`provision/Artifacts.ps1`, and `tests/code-oss-setup.test.ts`. LoKiEnte must
implement these contracts in a way that fits its existing modules; it does not
need LoKiGans project/game logic.

### 6.1 Code OSS web host

- LoKiGans verifies the VSCodium/Code OSS package using `product.json`,
  `server-main.js`, bundled `node.exe`, workbench files, and expected built-in
  extensions.
- It launches the REH web host using its bundled Node runtime, bound to loopback,
  with a dedicated port, `server-base-path`, `connection-token-file`,
  `server-data-dir`, `extensions-dir`, and default workspace.
- Kilo must be installed as an extension in that exact workbench profile and
  functionally tested. LoKiGans' Godot Tools evidence does not automatically
  prove Kilo extension compatibility.
- Code OSS requires WebSocket forwarding as well as HTTP, cookie/path isolation,
  and correct redirects. A static iframe alone is not a working integration.

### 6.2 Session and process lifecycle

- Sessions are managed per project; concurrent start/stop/close operations need
  locks and idempotent state transitions.
- A session is ready only after an authenticated HTTP response contains a
  workbench marker. Process creation alone is insufficient.
- Diagnostics are bounded and tokens are redacted before logging.
- Studio shutdown stops only the associated workbench process trees and removes
  their temporary connection secrets. Unrelated processes remain untouched.
- Session keys, connection files, and startup receipts must remain attributable
  to one installation and process identity, including after a crash.

### 6.3 Provisioning and system settings

- Artifacts have a fixed URL, version, expected size, and SHA-256; damaged
  packages are never activated. Downloads and installations use separate
  staging and active paths.
- The UI exposes an observable job state with action, step, progress, result,
  and error, and allows an explicit retry.
- Setup is recorded as successful only after package, path, runtime, and
  workbench checks pass.
- System settings use declared fields and verified configuration writes, not
  generic filesystem or shell APIs.
- A successful download, existing directory, or saved path does not prove a
  healthy runtime.

### 6.4 What must not be copied blindly

LoKiGans is a different product with its own project and data model. LoKiEnte
retains its existing Kilo roles, instructions, router endpoints, model-pool and
indexing checks, E.T. controls, provisioning reports, hybrid-manifest binding,
and installation compatibility. Code OSS must not bypass these contracts.

VSCodium, the REH web host, Node runtime, Kilo VSIX, and their licensing/update
channels require LoKiEnte-specific dated dependency evidence and hashes.
LoKiGans versions and hashes are not adopted as LoKiEnte release pins without
verification. No Code OSS or Kilo update is downloaded spontaneously by a
running Studio.

## 7. Operating modes

Existing roles and data flows remain authoritative:

| Role | Browser/workbench behavior | Model behavior |
|---|---|---|
| Local | Local LoKiEnte control-plane server; projects and parallel workbenches run on the same PC | Verified local models and router according to the current pool |
| HybridRemote | Local management UI on the host for status, provisioning, diagnostics, and controlled shutdown; default role remains a model host and does not open project workbenches unexpectedly | Provide verified model roles through LM Link; host manifest remains bound and locally protected |
| HybridClient | Control plane, projects, and workbenches run on the development PC | Only bound host models through LM Link; no local model fallback; local indexing follows existing policy |

LoKiEnte management remains reachable only on the respective computer by
default. HybridRemote exposes only the intended model services through the
existing LM Link path; the web UI is not thereby exposed to the network.

Start/stop ordering, machine reservations, mode switching, device identity,
host manifest, token handling, and conflict checks remain. A client must not
replace or rebind its host merely because the host is unreachable. Deviations
require a tested schema/migration change.

## 8. Settings, projects, and data migration

### 8.1 Installation settings

The browser manages only known, typed settings: installation path, operating
mode, model/index profile, update policy, project registrations, tool paths, and
optional local provider settings. Credentials stay in existing designated
environment variables or appropriate local credential storage. Secrets do not
belong in URLs, browser local storage, project files, diagnostics, or checkpoints.

Changes to models, token environment-variable names, indexing, and operating
mode use the same validation as the existing provisioner. Saving a UI value
without validating the effective Kilo/router configuration is not a successful
save.

### 8.2 Projects

Existing registrations and workspace identities are preserved. Project actions
cover opening registered projects, browsing for folders, searching for Git
repositories, cloning into a new target directory, and repairing a moved path.
Clone never overwrites existing files; URLs must not embed credentials. Repair
backs up the index and workspace before changing them.

Projects are not silently moved into a new layout. A migration maps legacy paths
to new sessions, verifies repository/workspace identity, and records the result.
LoKiEnte project rules and `.kilocode` configuration remain at their existing
project location.

### 8.3 Workbench profiles

The current VS Code user directory and personal data are not modified. New
Code OSS user and extension data live in LoKiEnte-owned installation paths.
Migration copies only explicitly approved non-secret settings and extension
data, creates a backup first, and can be declined or retried. Native VS Code
databases, sync state, and global security state are not edited directly.

Kilo and workflow configuration remain consistent across CLI, browser
workbench, and acceptance. Until all existing acceptance checks have migrated
to the new workbench, required Kilo CLI checks remain.

## 9. Browser provisioning and updates

1. The browser reads only locally confirmed setup status.
2. The user selects operating mode and model/index options; invalid combinations
   are rejected before work starts.
3. The backend checks installation reservations, existing profiles, manifest
   binding, free resources, and conflicting processes.
4. A job runs only allowed PowerShell setup actions; status and redacted
   diagnostics are persisted locally.
5. Each download is verified by size, SHA-256, and signature where required.
   Installations use staging paths.
6. Kilo CLI, effective configuration, workbench extensions, router, model
   files, and requested model checks are verified separately.
7. Active paths/version and the installation report are updated only after the
   complete check sequence passes.
8. On failure, the previous active state remains available; the job names the
   failed step and safe retry path.

The existing 48-hour minimum age for tool updates, update policies, release
checksums, and reports remain in force. “Update” must not blindly replace the
LoKiEnte web app, Code OSS, Kilo extension, models, and user settings as one
indivisible action. Component status and rollback points are visible individually.

## 10. Implementation phases and acceptance criteria

Each phase is a usable, verifiable step. Features not yet migrated remain in
the existing desktop workflow and are not advertised as browser-supported.

### Phase 0 — Inventory and contracts

- Inventory provisioning, startup/shutdown, Kilo, model router, hybrid,
  project management, workspace files, reports, security, and updates.
- Define data/process ownership and preserved paths.
- Test Code OSS web host and Kilo compatibility with an isolated minimal project;
  record version, extension host, model router, and WebSocket requirements.
- Select which current acceptance path migrates to browser first.

**Acceptance:** versioned risk/dependency inventory, configuration contracts,
and test matrix. Kilo installs and actually activates on the intended REH web
host; otherwise the phase is blocked and browser startup is not claimed successful.

### Phase 1 — Local control plane and management shell

- Pinned Node web server, local UI bundle, startup/shutdown state, and readiness probe.
- Browser startup through PowerShell bootstrap; loopback and session protections.
- Management view with status, diagnostics, and existing installation; no
  general shell or filesystem operation.

**Acceptance:** automated fresh start, browser access, invalid Origin/CSRF
requests, restart, and graceful shutdown. Other network devices cannot reach
the UI.

### Phase 2 — One Code OSS/Kilo workbench

- Verified Code OSS REH web package, Kilo extension, and isolated profiles.
- Session manager, authentication, readiness probe, iframe page, HTTP/WebSocket
  proxy, and targeted process shutdown.
- Move Kilo settings, router, workflows, and extension-start evidence to the new
  workbench.

**Acceptance:** a real managed project opens in the browser; Kilo responds
through the LoKiEnte router; unauthenticated workbench access, wrong project,
process crash, and Studio shutdown are handled correctly.

### Phase 3 — Multiple project tabs

- Unique session, user/workspace data, token, and state per project.
- Tabs for management and open projects; independent open, switch, and close.
- Connection/process loss is visible; stored project state can be reconstructed
  after server restart.

**Acceptance:** open at least two projects simultaneously, switch between them,
prove separate Kilo/workspace data, and stop only the selected session.

### Phase 4 — Browser project management

- Open registered projects, browse folders, search Git repositories, safely
  clone, and repair moved paths.
- Migrate existing workspace, `.kilocode`, and project identities.
- Report errors and duplicates without overwriting existing project files.

**Acceptance:** existing registration data is preserved; search is bounded;
clone and repair have targeted regression tests and backup evidence.

### Phase 5 — Browser provisioning

- Typed forms for installation mode, model/index options, update policy, and
  confirmations.
- Show running jobs, individual steps, transfer progress, acceptance, errors,
  and retries.
- Orchestrate existing PowerShell routines instead of duplicating their
  model/hardware validation.

**Acceptance:** fresh install and reprovision of an existing installation;
interrupted download, wrong hash, conflicting process, invalid options,
failure recovery, and successful Kilo/model checks.

### Phase 6 — System settings, diagnostics, and updates

- Manage paths, profiles, operating mode, runtimes, reports, and update state
  in the browser.
- Repair/rollback and report export with warnings about local paths/metadata.
- Show version/component status and state of each active workbench consistently.

**Acceptance:** settings survive app restart and reprovisioning; rollback
preserves projects, settings, and data; no secrets enter diagnostics or
browser storage.

### Phase 7 — HybridRemote and HybridClient

- Host remains a model provider with bound manifest and guarded LM Link.
- Client manages its browser workbench locally and routes only to the bound host.
- Represent ordering, PC reservations, manifest transfer, connection errors,
  exclusion of local fallback, and shutdown in UI and backend.

**Acceptance:** real two-computer tests for host startup, manifest, client
startup, model requests, connection loss, host change, shutdown order, and
reprovisioning. Missing target evidence is BLOCKED/UNVERIFIED, not PASS.

### Phase 8 — Desktop retirement and release

- Accept new browser installation and upgrades on target machines.
- Deprecate the desktop launcher only after the parallel period; never
  automatically delete user profiles.
- Rebuild installers/checksums, verify payload, and update documentation/release notes.

**Acceptance:** repeatable install, update, repair, rollback, workbench
operation, Local/Hybrid target acceptance, and evidence that registrations,
projects, and personal settings remain. Only then may browser UI be described
as the default and VS Code as replaced.

## 11. Test strategy

| Level | Required evidence |
|---|---|
| Unit | Config schema, project identities, session locks, token redaction, port selection, path/Origin checks, job states |
| Integration | HTTP API, CSRF/Origin, WebSocket proxy, Kilo profile, PowerShell job, update staging, and process shutdown |
| Browser | Project tabs, settings, status/error states, reconnect, focus/clipboard, and iframe sizing |
| Regression | Existing router, hybrid, Kilo, E.T., provisioning, startup, and project migration tests |
| Target PC | Real Windows x64 Code OSS/Kilo runtime, model chat, parallel projects, resources, restart/update, and target acceptance |
| Release | Installer bytes, embedded sources, checksums, local readiness, and preserved upgrade data |

Mockups or synthetic workbench responses do not prove real Kilo activation or
model routing. Unit and browser tests do not replace real Windows and
two-computer acceptance.

## 12. Migration, compatibility, and fallback

- Keep the old desktop launcher as a clearly marked fallback during the phases.
- Do not rename or delete provisioning reports, `installation-mode.json`,
  `hybrid-host.json`, `toolchain.json`, model pool, router state, or project
  registrations before migration has read and verified them.
- New data formats have a schema/version, atomic writes, backup, and explicit
  recovery path.
- Store Code OSS user data separately from the existing VS Code profile.
- Rollback selects a verified previous app version; it does not remove user
  projects or independently installed programs.
- A failed migration keeps the old startup path available and reports exactly
  which data was left untouched.

## 13. Open evidence and release blockers

The following items remain open until actually tested and must not be recorded
as resolved:

1. Kilo extension activation and complete workflow support on the specifically
   pinned VSCodium/Code OSS REH web host.
2. Supported Kilo extension source, update channel, licensing/distribution
   terms, dependencies, and fixed checksums.
3. Real WebSocket/redirect/cookie transport for the installed Code OSS version
   inside the planned LoKiEnte route.
4. Correct shutdown of the complete, uniquely identified workbench process tree
   on Windows without terminating unrelated processes.
5. Memory and resource use with multiple Code OSS/Kilo projects open.
6. Design of the first PowerShell bootstrap UI without an insecure interim
   installation or conflicting simultaneous provisioning.
7. Two-computer acceptance for the final browser and hybrid workflow.

A failed or unexecuted check blocks the affected release. A different editor
or changed Kilo behavior is a product decision, not a silent technical substitute.

## 14. Reference knowledge and existing LoKiEnte contracts

Local LoKiGans reference checkout: `D:\Sources\LoKiGans`. Particularly
relevant are `server/code-oss.ts` for package/session checks, `server/main.ts`
for API routes/iframe/shutdown, `ui/CodeOss.tsx` for workbench state,
`server/tool-setup.ts` for progress jobs, and `tests/code-oss-setup.test.ts`
for package integrity and browser integration. This specification adopts the
lessons and requires LoKiEnte-specific tests; LoKiGans itself is not a runtime
dependency of LoKiEnte.

LoKiEnte remains governed by its existing references:

- [Security and privacy](../../SECURITY.md)
- [Hybrid operating modes](../usage/hybrid-modes.md)
- [Technical provisioning guide](../../Quellpaket/README.md)
- [Validation evidence and limits](../../Quellpaket/VALIDATION.md)
- [Development and release workflow](../development/README.md)

If this SSOT differs from existing implementation, document the current state
honestly. A specification does not replace migration, tests, target acceptance,
or security review.
