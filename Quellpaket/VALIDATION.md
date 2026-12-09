# Provisioning package validation

[Deutsch](VALIDATION.de.md)

## Mode stop with shared LM Link - package 2026.12.09.2

With LM Link enabled, `lms ps` also lists instances hosted on connected peers.
Stop, Configure reset, model-pool ownership and loaded-profile checks now ignore
instances whose `deviceIdentifier` belongs to a listed peer other than this
device. Missing, unlisted or own-device identifiers and collisions with local
instance ids still block. Stop leaves LM Link unchanged unless `-DisableLmLink`
is passed; Local startup, Configure and setup tolerate a stable enabled Link and
block only while it is starting or stopping. `Test-StopOperatingMode.ps1` covers
default keep, explicit disable, peer instance and unknown device;
`Test-HybridRuntime.ps1` covers the filter and Link-state checks. Target
acceptance: stop HybridRemote with a peer model loaded, then provision Local.

The desktop collector appends launcher logs with shared read/write access and
retries brief locks; acceptance reads them with shared access and tolerates the
atomic status-file replacement. Previously a concurrent `File.ReadAllText` could
make the collector fail with a sharing violation after the probe output was
already written. `Test-DesktopRunner.ps1` holds a read-only lock on a live log
and requires the child output and exit status to survive it.

## Manifest discovery and installation paths - package 2026.11.30.4

The paired main/package/usage guides distinguish Local, Remote first and Client
after the host is active. Client Configure accepts an explicit `-RemoteManifestPath`
or discovers `hybrid-host.json` beside its installer, ahead of an older saved path.
It derives the device identifier and preserves checks against saved/explicit
bindings. Keep reuses its saved runtime without requiring a new manifest; changed
explicit host inputs require Configure. Updating an installer preserves the
adjacent manifest.

`HybridManifest.ps1` supplies the same complete manifest preflight to Windows
PowerShell 5.1 bootstrap and PowerShell 7 setup/runtime. Invalid input is rejected
before prerequisite/model mutations. `Test-HybridManifest.ps1` covers path
precedence, saved-path reuse, device selection, malformed/unverified data, Keep
and the actual generated bootstrap selection. Installer tests verify shared code
parity, embedded bytes and checksums. Real two-PC/GPU/Kilo acceptance remains separate.

## Current-directory provisioning - package 2026.11.30.3

All three standalone installers and `Provision-Run.ps1` now default to the current
PowerShell working directory. The paired root READMEs contain a mode table and
complete provisioning commands, explicitly using `-InstallRoot (Get-Location).Path`.
Usage guides and target test commands use the same destination convention; separate
installation directories and exclusive operation still apply.

`Test-InstallerModes.ps1` runs the actual initialization of every generated installer
under Windows PowerShell 5.1 and PowerShell 7 with different script/working directories,
a working path containing spaces and special characters, and an explicit override.
It also checks fixed roles, syntax, embedded source bytes and checksums. Entry-script
tests cover the helper's current-directory default and preserved explicit targets.
These checks do not install tools or replace two-PC/GPU/Kilo target acceptance.

## Operating-mode completion - package 2026.11.30.2

The client now activates its paired LM Link for Configure/start/explicit acceptance,
with bounded connection checks and actionable offline/binding/busy errors. Keep
only restores saved configuration; it does not start models/Link, download models
or claim new inference. Invalid manifests fail before existing models are changed.
Repeated host startup preserves connected clients; changed active host contracts
require a stop. Bootstrap and direct setup reject open managed editor profiles
before package/tool writes. Single-model stop verifies that unload really completed.

Client Off, OnDemand and Automatic indexing are implemented. Verified embeddings
remain local/CPU with client RAM checks and the same router/LanceDB/acceptance
contract; remote coding models remain bound to the host. Pending CPU ownership can
be recovered separately from remote pending loads. Stop also cleans up owned client
CPU embeddings, including valid incomplete pool states.

New `Test-HybridHost.ps1` and `Test-HybridKeep.ps1` exercise the actual lifecycle/setup
code with synthetic app boundaries and real state files. The embedding suite now
checks a GPU-less client with a loaded remote LLM, local CPU inference and targeted
cleanup. Mode tests include pre-provisioning editor exclusion; controller tests
cover the remote error codes. The [ordered target test plan](../docs/usage/hybrid-tests.md)
in the repository covers baseline Local, isolated host/client, mutual exclusion,
restarts, failures, updates and all indexing modes. Direct CIM and junction cases
remain blocked by this execution environment; actual two-PC/GPU/Kilo acceptance
is still required. No target PASS or publication is claimed.

## Exclusive operating modes - package 2026.11.30.1

The branch implements separate Local, HybridRemote and HybridClient installers,
fixed directory roles, machine-wide startup coordination, explicit stop and an
LM Link adapter with device/file/variant/instance checks. Identical model file
paths on more than one device are rejected before `lms load --exact`: the CLI
implementation chooses the first exact path, independently of the preferred
device in this branch of its implementation. Host GPU placement is retained in
the manifest and passed explicitly for remote loads. Every remote role must pass
chat, tool-call and tool-result-round-trip checks; the router checks device evidence
again before forwarding. None of these source changes establishes target acceptance.

New suites:

- `Test-OperatingMode.ps1`: native child-process contention, simultaneous starts,
  crash recovery, persistent Link reservation, invalid role reuse and corrupt state.
  Uses actual Windows mutexes and files; CIM inventory is substituted.
- `Test-OperatingModeDiscovery.ps1`: real Windows argument parsing and native
  process start times with synthetic CIM records, including surviving routers,
  editor collectors, unrelated processes, missing evidence and PID reuse.
- `Test-OperatingModeCompatibility.ps1`: real mutex, JSON and atomic file-replacement
  operations under Windows PowerShell 5.1, with synthetic process discovery.
- `Test-StopOperatingMode.ps1`: the real stop entry body and mutex/files, with
  synthetic editor/router/model/Link boundaries. Open windows and foreign instances
  prevent unload/Link disable; owned cleanup and interrupted empty setup can stop.
- `Test-HybridRuntime.ps1`: real model-pool orchestration/files with synthetic
  CLI, HTTP and LM Link boundaries. Covers remote role tests, device disconnect,
  ambiguous local/remote copies, busy/foreign instances and no local fallback.
- `Test-HybridRouter.mjs`: real loopback HTTP, refusal of wrong/missing device
  evidence before forwarding and per-request observed-device logging.
- `Test-InstallerModes.ps1`: fixed roles, common embedded payload, exact source
  bytes, embedded/runtime guard parity, PowerShell parsing and all SHA-256 files.

Relevant existing model, router, provisioning/profile/report, launch, reprovisioning,
extension and acceptance regressions are run as part of this change. The native
desktop-collector probe now retries short sharing violations while its status is
atomically published; it still requires actual child-process/output/exit evidence.
Controller-error fixtures explicitly substitute machine coordination, which is
covered independently above.

Environment limits: the direct Windows CIM query is blocked here (no CIM resource
access). The full existing bootstrap suite stops at its junction-creation case
with Access denied after its preceding parser/payload/traversal checks pass.
The existing installation-location suite reaches the same blocked junction case
after its copy/preservation/rollback checks pass.
These are blocked checks, not successful native end-to-end startup evidence.
No real two-PC LM Link, GPU or VS Code/Kilo target acceptance was run for the new
roles. HybridClient supports Dual and Off/OnDemand/Automatic CPU indexing. Run real fresh
installation, reprovisioning, role conflict/start race, host/client outage, model
change, exact device binding and visible Kilo response acceptance on both PCs
before PR/release publication. Actual reports stay local. No Docker/Hyper-V is used.

CLI contract was checked against `lmstudio-ai/lms` load implementation
`7793014a3dc27ca2716c9ebc763b22e278c3bc1b` and LM Link status schema in
`lmstudio-ai/lmstudio-js`, `LMLink.ts` blob
`d09973a0961f0b71f3feb5a406756b3a6003d88b`.

## Kilo webview initialization and request correlation - package 2026.11.27.12

The new target report uses helper 0.3.9, VS Code 1.148.0 and Kilo 7.8.32. All ten
installed dependency checks pass. The real work profile, extension activation,
catalog and embedded Kilo read-tool/final-answer round trips pass for coder-high,
coder-fast, review and fast. The sole FAIL is the five-minute webview correlation
timeout; visible-response observation is consequently BLOCKED. Indexing is Off,
so embedding evidence is NOT_APPLICABLE. Complete target acceptance remains open.

Two implementation gaps are addressed. Previously the test opened Kilo only
when submitting its final UI prompt. Kilo 7.8.32's terminal action awaits the
webview-ready handshake, while its PromptInput ignores triggerTask when the
backend is disconnected. Focus is now a separate step before dependency/model
checks, allowing initialization during those checks. Focus is explicitly not
counted as backend/inference evidence; the real nonce exchange remains mandatory.
Separately, the router looked only in the last user message. Later user-role
context could hide the actual prompt's nonce, including on tool follow-ups. It
now finds the most recent user nonce across string/text-part messages and never
uses assistant/tool-only echoes. Real local HTTP regressions reproduce the old
correlation defect and verify these cases. The supplied report alone cannot
establish which gap caused the target's missing correlation; it lacks request
phase evidence. No claim is made that the target UI has passed.

The router records request_received and correlated timeout metadata without
payloads. webviewExchange retains bounded, whitelisted receipt/switch/completion/
failure evidence with hash, route, request ID and reply-match flags. No observed
request has a separate 60-second failure; received requests keep the five-minute
completion deadline. Unfinished and completed-but-unmatched responses are
distinguished. Unrelated requests, invalid hashes and cancellation cannot produce
PASS. The native terminal retains phase updates through the existing progress
stream. No task is automatically retried or duplicated. The final actual visual
confirmation remains required. Router runtime 2026.11.27.3 forces guarded restart
of idle older processes so the deployed fix is active, including Keep mode; busy
older routers are preserved. Fresh-process readiness also checks runtime version.

Pinned primary contracts inspected: Kilo v7.8.32
[terminal action](https://github.com/Kilo-Org/kilocode/blob/v7.8.32/packages/kilo-vscode/src/services/code-actions/register-terminal-actions.ts),
[PromptInput](https://github.com/Kilo-Org/kilocode/blob/v7.8.32/packages/kilo-vscode/webview-ui/src/components/chat/PromptInput.tsx),
and [KiloProvider](https://github.com/Kilo-Org/kilocode/blob/v7.8.32/packages/kilo-vscode/src/KiloProvider.ts).

Validation: 112 JavaScript tests across 16 files PASS (0 skipped) and all 17
selected PowerShell suites PASS. This includes eight new real HTTP/file webview
evidence regressions and 20 router lifecycle checks, including idle-old-version
replacement and busy-old-version preservation. The existing full acceptance
regression also verifies sidebar focus before native/model checks. A separate
side-by-side run of the previously committed router and current source completes
the same HTTP request with trailing user context: the old implementation loses
the correlation, while the current implementation verifies nonce hash and reply.
All pre-existing model, native launch, configuration parity, reporting, secrets,
security/sync and unattended-provisioning regressions remain in the selection.

New regressions use real Node/HTTP/files with explicit synthetic model/UI
boundaries. Full target VS Code/Kilo/LM Studio UI acceptance remains UNVERIFIED
until rerun on the target PC. Docker and Hyper-V are not used or required.
PR, main merge and release remain gated on successful complete target evidence.

## Isolated dependency imports and terminal progress - package 2026.11.27.11

The supplied target report (helper 0.3.8, VS Code 1.148.0, Kilo 7.8.32) passes
the real host, trust, helper hashes, Git project, discovery, work-profile parity,
Kilo activation and embedded executable. Nine of ten dependency checks pass.
Ripgrep fails because Test-Toolchain.ps1 did not load ModelSelection.ps1, which
defines Assert-ShadowDirectPath. Inference and visual checks were correctly
BLOCKED after that prerequisite failure. This report does not establish full
target acceptance. The dependency entry point now explicitly loads the guard.

The regression extracts and executes the actual entry-point import statement in
a fresh PowerShell process, with no parent setup imports. Real missing-file and
bad-hash guards are exercised; an explicit fixture supplies the executable's
version boundary. Both successful and failed dependency reports retain ten case
results, starts, durations and sequence/timestamps. This closes the gap where
setup's preloaded functions hid missing imports in the separate test process.

Each host check publishes START before executing and retains ordered result
events. Dependency snapshots are published before/after every action. The native
coordinator merges both streams, prints each event once, includes brief steps
that finish between polls and emits 15-second heartbeats for long steps. Trust
and visual-confirmation waits identify required user action. Failed dependency
details appear directly in the parent verdict, and partial dependency evidence
is retained when the native command fails. Progress preserves verdicts; terminal
snapshots, cancellation and persistence-failure results cannot produce PASS.

The fresh-process/progress regression covers nested starts, retained short
results, durations, timestamp order, deduplication, waiting/heartbeat intervals,
redaction, wrong-run exclusion, final FAIL/BLOCKED and no post-completion updates.
The actual coordinator launch regression also consumes nested events completed
before its first poll and the existing persistence-failure fallback. JavaScript
regressions verify that START is persisted before activation, and cancellation
ends the interrupted step as BLOCKED. Desktop/UI and Kilo boundaries in these
regressions remain explicit fixtures; they do not prove GPU/model inference.

Validation: 104 JavaScript tests in 15 files PASS (0 skipped), and all 17
selected PowerShell suites PASS, including the new 21-check import/progress suite
and 60-check coordinator suite. The policy fixture now imports Runtime.ps1 as
the production entry point does; its initial missing-import failure and passing
26-check rerun are retained in local validation evidence. The previously
committed import list separately reproduces the exact missing-path-guard error.
Router recovery, model loading/reset/memory accounting, production profile,
desktop runner, reporting and unattended provisioning regressions also pass.

Complete target VS Code/Kilo/LM Studio acceptance remains UNVERIFIED until the
next run on the target PC. No Docker or Hyper-V is used or required. No PR, main
merge or release is authorized by synthetic regression success alone.

## Deleted installation files and orphaned router - package 2026.11.27.10

The next provisioning excerpt attempts all four model-role checks, reloads the
primary model and then stops on missing router-control credentials. The user
deleted everything except models before provisioning. The message establishes
that an endpoint answered as the expected router; it alone does not identify the
Windows process or prove every model check passed. A Node router may outlive its
console and removed files. Previously a missing pool file skipped the early
shutdown, so this was detected only after model work; matching healthy routers
could also be reused without checking whether control credentials still existed.

Configure now checks/stops the router endpoint before model work even without
previous pool state. Authenticated shutdown remains the usual path. Missing
credentials permit recovery only after validating the loopback listening PID,
exact Node executable and 12-argument launch contract for this installation,
routing digest, PowerShell/controller paths, current Windows owner SID and
creation time against a bound process handle. The same PID/digest must remain
idle at a second health check. Only that process is stopped, with bounded waits;
foreign/busy/unverifiable processes and incorrect existing credentials are not
force-stopped. CIM operations have five-second timeouts. Port freedom is checked.
Recovery metadata is saved/backed up without secrets and embedded in provisioning
diagnostics; preflight returns routerReset evidence. The desktop lifecycle also
refuses silent reuse when credentials are missing. Router wire protocol is unchanged.

The lifecycle regression starts real Node/HTTP children and deletes all fixture
files except models while a router remains alive. It exercises actual setup
preflight, credential recovery/recreation, authenticated reprovisioning, file
reuse with SkipModelDownload, and fresh-file download/copy/hash verification.
Negative cases cover wrong user, executable, PID, port/address, install/config/
controller paths, process creation time, extra arguments, digest, denied metadata
and a newly busy state. Real Windows argv parsing and process handles are used;
CIM/listener metadata, curl transport and LM Studio are explicit mocks. Small
synthetic files do not establish successful GGUF inference or live downloads.

The combined 15-file JavaScript group passes 104 tests without skips/failures.
All 16 selected PowerShell suites pass, including the new reprovisioning lifecycle
(29 checks, repeated after binding fixture cleanup to owned process handles),
router lifecycle (18), model pool (51), native model-load failure handling (29),
partial GPU offload (14), Configure reset (23), model-action policy, acceptance
launch/policy/provisioning/native deadlines, VS Code profile/settings, desktop
collector, report (14) and automatic options. The report regression confirms that
recovery metadata is embedded. These are development regressions with the
boundaries described above, not target GPU acceptance.

A direct native CIM query is BLOCKED by this development host's client policy.
No alternate access bypass was used. Real target process identity/recovery,
first provisioning with and without downloads, reprovisioning and complete
GPU/Kilo/VS Code acceptance remain UNVERIFIED until rerun on the target PC.
PR, main merge and release still require successful target evidence. The tests
and target workflow do not require Docker or Hyper-V.

## Prepare VS Code/Kilo startup settings before trust - package 2026.11.27.9

The next target text report uses helper 0.3.6 and VS Code 1.148.0. Host, trust,
helper source hashes, generated Git project and Kilo discovery pass. Parity fails
on exactly two settings: extensions.autoUpdate is modified and
terminal.integrated.commandsToSkipShell is added. The other five baseline files
are byte-identical. Activation, runtime/dependency and all model cases are BLOCKED.
The report records key names rather than old/new values; no inference succeeded.

These keys match verified upstream startup behavior. VS Code 1.125 documents
automatic migration of legacy false to the new off enum; the 1.124 source still
accepts the old boolean schema. Kilo 7.8.32 adds four Windows Agent Manager command IDs
to the terminal skip list during activation. Sources:

- [VS Code 1.125 release notes](https://code.visualstudio.com/updates/v1_125#extension-auto-update-setting)
- [VS Code 1.124 configuration source](https://github.com/microsoft/vscode/blob/1.124.0/src/vs/workbench/contrib/extensions/browser/extensions.contribution.ts)
- [Kilo 7.8.32 startup source](https://github.com/Kilo-Org/kilocode/blob/v7.8.32/packages/kilo-vscode/src/extension.ts)

Setup now queries the actual installed Code version, records a version test and
saves the observation in toolchain.json/provisioning-report.json. The shared work
profile uses the supported off enum for 1.125+ and false for older versions. It
prepares Kilo's four Windows terminal commands while preserving custom entries,
backs up changes and remains idempotent. Invalid terminal lists and unknown Code
versions fail before overwriting settings. Profile preparation reports success.
Acceptance keeps its complete settings-value/effective-scope and source checks;
no differences are whitelisted and no baseline is refreshed after startup.

The combined 15-file Node run passes 104 tests without skips/failures. New native
PowerShell-to-Node integration covers 1.105.1 and 1.148.0 profile preparation,
unchanged files after known upstream initialization, full configuration parity
and continued rejection of real changes to both reported keys. All nine selected
PowerShell suites pass: production launch (58 checks), profile/VSIX (48), actual
setup/profile preservation and unknown-version rejection (8), acceptance policy,
provisioning integration, native deadlines, desktop collector, provisioning
report and automatic options. Existing clone/junction host limitations are unchanged.

The native profile generation and startup-transform regression uses real
PowerShell/files; VS Code APIs and upstream transforms are synthetic boundaries.
It does not establish real target GUI/model success. Rerun this exact candidate on
the target PC. Target acceptance remains UNVERIFIED; PR, main merge and release
continue to wait for successful target evidence. Docker/Hyper-V are not required.

## Settings parity and retained failure evidence - package 2026.11.27.8

The supplied text attachment contains a completed FAIL report from helper 0.3.5.
Real VS Code, Workspace Trust, matching helper modules, generated Git project and
Kilo discovery passed. Production configuration then failed on settings.json's
raw SHA-256 comparison. All activation/dependency/model checks were BLOCKED and
no inference was established. No report-persistence error appears in this run.
The report does not include the baseline/current settings difference, so it cannot
establish whether formatting or an actual value change caused the mismatch.

The settings file now requires the same full set of JSONC keys/values as the
prelaunch production baseline. BOM, comments, trailing commas, indentation and key
order can change without changing configuration. Added, removed and modified
values still fail, as do effective setting/scope overrides and changed Kilo
configuration. The other five configuration/source files retain exact byte checks.
Both byte hashes and settings semantic hashes are recorded. Partial parity
evidence survives failure: checked file hashes, changed key names and effective
scope mismatches are retained without copying setting values into differences.
No baseline is refreshed from potentially altered settings and no trust policy
is relaxed. The test continues to use the actual production profile.

The combined 14-file JavaScript run passes 102 tests without skips/failures.
The nine configuration cases cover JSONC formatting, real added/removed/changed
values, malformed content, source-byte changes, effective-scope overrides and
owned-project/profile identity. The acceptance-runner regression also proves a
configuration failure and its partial key-level evidence are persisted before
activation/inference is blocked (mocked host/configuration boundary).
All eight selected PowerShell suites pass: production launch (56 checks), policy,
provisioning integration, native deadlines, profile/VSIX, desktop collector,
provisioning report and automatic options. These checks do not establish real
target GPU/model/GUI success. Earlier clone/junction host limitations are unchanged.

The original target's precise setting change remains unknown without its baseline
and current settings. If a real change remains, the next report must identify its
keys instead of hiding it. A successful target model/GUI acceptance remains
UNVERIFIED; rerun this exact package there before PR, main merge or release.
Docker and Hyper-V are not required.

## Windows acceptance report replacement - package 2026.11.27.7

The next target run stopped immediately after Workspace Trust with EPERM while
renaming a complete temporary file onto acceptance.json. A native Windows
reproduction holds the destination open with FileShare.ReadWrite, without Delete
sharing, and produces the same EPERM/rename failure. The PowerShell coordinator
previously polled that file with Get-Content. The reported line alone cannot
identify which process held the handle; external readers may cause the same error.

The coordinator now reads complete snapshots through a stream sharing ReadWrite
and Delete. Atomic writes retain the destination and retry EPERM/EACCES/EBUSY for
up to five seconds. Other errors fail immediately. If replacement remains blocked,
the complete temporary snapshot is retained, acceptance stops with FAIL and writes
acceptance.failure.json plus JUnit. The coordinator consumes that terminal result,
updates latest.json/JUnit and exposes it to provisioning. Reload protection and
owned-workspace reuse recognize the failure report too; current Workspace Trust
is still checked by VS Code. Report persistence errors are identified separately
from trust/model/activation failures. Terminal JSON is published after its JUnit.

Test-AcceptancePersistence.mjs passes six checks: transient replacement codes,
permanent locks with retained evidence, immediate unrelated errors, the native
Windows lock/release reproduction, a terminal fallback with no native/model work,
and 150 actual Node writes concurrent with 150 actual PowerShell snapshot reads.
The production-launch regression passes 56 checks, including coordinator fallback
consumption with the old primary report still RUNNING and latest.json set to FAIL.
Its GUI boundary is synthetic; this does not prove target inference or rendering.

The combined 14-file JavaScript regression passes 98 tests without skips or
failures. All eight selected PowerShell suites pass: acceptance launch, policy,
provisioning integration, native deadlines, VS Code profile/VSIX, desktop runner,
provisioning report and automatic options. These include a real console-free
WinExe collector/child process. Existing model-selection/clone/junction branches
from the preceding candidate were not rerun; their recorded host restrictions
remain separate from target acceptance.

Target acceptance with this exact candidate remains UNVERIFIED. Rerun provisioning
and acceptance on the target PC. No Docker or Hyper-V is needed. No PR, main merge
or release is made before successful target evidence.

## Automatic model options and Configure model reset - package 2026.11.27.6

The next target setup stopped after verifying existing model files: a manually
loaded LM Studio model had no surviving LoKiEnte ownership record after runtime
state was deleted. Configure now stops the known idle managed router, unloads
uniquely identified local LM Studio instances through bounded targeted REST calls
and verifies an empty loaded-model list before recommendation hardware measurement
and smoke tests. This is an explicit Configure operation; active local inference
may be interrupted. Model files and normal runner/controller ownership guards are
preserved. Missing explicit custom Single-model files still produce the manual
download instructions before disrupting a running model. Keep never resets models.

New switches pass through the PS5.1 bootstrap, JSON child request and PS7 setup:
UseRecommendedModelsBasedOnGPU selects current GPU/RAM recommendations without model
prompts (Configure, exact existing-file reuse and missing-file downloads);
SilentMode explicitly confirms the initial installation prompt for this invocation;
WorkspaceTrust prefers an owned previously trusted acceptance project in the same
work profile. Reports keep fresh run IDs while the project/workspace path stays
unchanged. VS Code must still confirm actual current trust; new/deleted profiles,
revocation and missing history may require the ordinary trust interaction. No
trust database or global security option is edited. The visible Kilo-response
check remains manual and is covered by cancellation/the overall deadline.
LM Studio catalog discovery is bounded to 30 checks. Confirmation origin, automatic
selection strategy/hardware and model-reset outcomes are recorded locally.

Local regressions: 92 JavaScript tests passed in the combined 13-file run.
The PowerShell group passed 27 suites; native Git clone and junction creation
remain BLOCKED by this development host. Additional existing model-selection and
bootstrap junction branches share that host restriction. New option tests passed
20 checks with actual hashes/files and a real JSON/PowerShell handoff; Configure
reset passed 23 checks reproducing the lost-ownership error, targeted unload,
post-unload evidence and unchanged normal ownership rejection. The production
launch suite passed 53 checks, including actual Git project reuse with a fresh
report ID. Model-pool lifecycle 51, native failure handling 29 and partial GPU
offload 14 checks passed; real setup integration proves automatic recommendations
reach the pool without prompts and Keep does not call the reset.

This candidate does not change a running installation/test on another computer.
Actual GPU/model unload, inference and GUI acceptance must be rerun there with
this exact package. Target acceptance remains UNVERIFIED; PR, main merge and
release wait for successful target evidence. Docker and Hyper-V are not required.

## Startup discovery, Output feedback and production-profile acceptance - package 2026.11.27.5

The next target diagnostics showed a trusted host, then BLOCKED acceptance in
under four seconds because Kilo was queried before discovery completed. The same
host activated Kilo about twelve seconds later. No model round trip ran. The
generated project lacked a Git repository/first commit. A third-party Swagger
Viewer document-change handler emitted 153 renderer errors while the already
finished test window continued forwarding logs. This upload contained diagnostics
and acceptance evidence, not a new provisioning report.

This candidate waits for Kilo discovery and records installed/visible extension
evidence separately. Its synthetic project gets an owned Git repository and
initial commit through real bounded Git commands, without inherited Git write
redirections, hooks or signing. User repositories are preserved. Kilo's worktree
manager requires a commit as its starting point.

Acceptance now uses the actual managed work profile and installed extension
directory. Desktop and test share their native collector, launch arguments,
environment builder and workspace generator. Already-open managed windows block
the launch. Configuration/source file hashes, explicit effective settings, exposed
user/workspace scopes and the saved versus running Kilo configuration must match.
Inherited default object keys remain allowed. Extensions visible in the actual
host are recorded. The sidebar command asks to close its window, then starts the
same native acceptance through a hidden runner.

Identical recent VS Code warning/error blocks, including stack continuations,
are compressed per source with silent counters and original source paths. Distinct
errors remain visible; original logs retain all occurrences. This breaks Output
feedback without changing the third-party extension. Completion is announced after
the report is saved, background forwarding stops in that test window, and a
completed run is not replayed after an Extension Host reload. Cancellation and
the overall deadline block acceptance, terminate its native child and retain
command evidence. They cannot establish a late inference PASS.

Local evidence: 89 JavaScript cases passed in the combined 13-file regression
run. The PowerShell run passed 22 suites; native local Git clone and junction
creation remain BLOCKED by the development host's Windows restrictions. The new
production-launch regression passed 28 checks with actual Node/Git/files/workspace
preparation and a synthetic GUI boundary, including early editor exit. Native
collector exit status is written atomically using bounded temporary paths. The
additional bootstrap suite is BLOCKED at junction creation on this host. The controlled document-change feedback
test becomes quiescent while forwarding distinct new errors. Replaying the supplied
renderer log compresses 153 Swagger messages to its two distinct blocks, suppressing
170 duplicate warning/error blocks (3,643 lines) across that source.

Real VS Code/Kilo/LM Studio and visual acceptance on the target PC are still
UNVERIFIED. No Docker or Hyper-V is required. Reprovision this branch's generated
installer, close the managed windows and rerun the native test. PR, main merge
and release remain gated on successful target evidence.

## Target report follow-up - package 2026.11.27.4

The supplied Windows run of build 2026.11.27.3 finished with warnings. Its live
acceptance recorded one host PASS and eight BLOCKED cases because Workspace Trust
was not granted. Kilo/UI inference was not executed in that acceptance run.
The other provisioning smoke checks passed for three models; coder-high remained
deferred. The deliberate no-model CLI capability probe was the only nonzero
native command. A missing registered project directory is a separate repair warning.

Corrections in this build:
- Launch the installed startup helper 0.3.2 in an ordinary, isolated VS Code
  window, replacing the extension-development/test launch. Trust remains enabled;
  the user can open Manage Workspace Trust, has ten minutes to decide, and the
  incremental report/console identifies the waiting phase. No trust database or
  global security setting is edited.
- Compare the LM Studio total-minus-GPU allocation against host RAM, and the GPU
  allocation against VRAM, retaining the 3 GiB/1 GiB reserves. Both single-model
  and pool paths use the same check. Invalid or low-confidence estimates still
  cannot authorize a normal load. The reported hardware/estimate combination is
  covered by a synthetic regression; real loading must be retested on the target.
- Preserve scalar context/memory/boolean values in JSON rather than converting
  pipeline-decorated numbers to empty objects.
- Mark the exact negative capability probe EXPECTED_NONZERO_EXIT while retaining
  its exit code and streams. Actual model/runtime/authentication failures remain
  errors. Historical log replay retains its severity label without producing a
  new live error notification.

Local regression evidence: 70 JavaScript cases across the combined ten-file run
passed; model-pool lifecycle 51, partial GPU offload/memory boundaries 14,
single-model fit 6, native model failures 29, CLI compatibility 16, CPU embedding
47, report serialization 13 and acceptance policy 25 checks passed. The initial
broad native-deadline check exceeded its limit under load; process startup now
uses the same command budget, and the unchanged seven-case native/config/logging
suite passed after that correction. Native Git clone and junction creation remain
BLOCKED by this agent host. Windows PowerShell 5.1 audit passed all 51 checks, including its extracted
capability-helper dependency. Final targeted diagnostics/startup checks passed
20 cases, including current startup errors versus dated historical backfill.
This fix is a candidate on its own branch. A new successful target run, including real Kilo
responses, is required before a PR, main merge or release.

## Provisioning diagnostics, native launcher and project repair - package 2026.11.27.3

This build adds incremental schema-2 reporting, bootstrap handoff evidence, redacted
native stdout/stderr and partial acceptance preservation. The desktop shortcut targets
a compiled Windows GUI executable; real child-process/argument/redaction tests verify
that the collector needs no console. A launch/version/profile handshake is required
before the desktop script claims VS Code startup. Kilo discovery handles delayed
registration and records installed manifests separately from active host extensions.

Target acceptance has no Docker/Hyper-V prerequisite. Its native dependency checks
include a synthetic local Git clone in addition to the installed Kilo/config/tools/search.
Project selection retains existing folders and adds bounded Git discovery, cloning
and repair with backups and preservation of task/checks/custom settings.

Relevant new tests: Test-ProvisionReport.ps1 (real files/process outputs),
Test-DesktopRunner.ps1 (real GUI-subsystem executable and child collector; synthetic
host handshake), Test-KiloStartup.mjs (simulated extension registry), Test-ProjectGit.ps1
(real Git and filesystem repair), Test-ProjectSelection.ps1 and Test-LauncherIcon.ps1.
The GUI dialog and real VS Code/Kilo/LM Studio inference still require target acceptance.

The native Git clone test is BLOCKED in this agent session because Windows denies
MSYS NtCreateDirectoryObject with 0xC0000022. Independent Git discovery/repair checks
continue against a separately initialized fixture and are not counted as successful
cloning. Existing junction tests are likewise blocked by access denial. Neither a VM
nor a container would turn these into evidence for the target machine; no such workaround
is used. Missing target-machine evidence remains explicitly unverified.

## Live toolchain acceptance and unified output - package 2026.11.27.2

Provisioning offers a live acceptance run after setup. Explicit RunAcceptanceTest
and SkipAcceptanceTest switches pass through the standalone bootstrap and request
handoff. Empty interactive input selects Run. Skipping records SKIPPED in both
JSON and JUnit and leaves provisioning with an unverified warning. FAIL exits 1;
BLOCKED exits 2; an explicit skip exits 0 without claiming verification.

The live runner uses the installed desktop VS Code and its real Extension Host
test interface, installed Kilo extension/bundled executable, prepared local-only
configuration and LM Studio. It checks extension dependencies, standalone and
embedded CLI configuration/tool imports/search, each configured model's actual
read-tool/final-answer round trip, and a real Kilo webview request. Dual-mode
router evidence correlates only a random nonce hash and response-match flag;
raw prompts and completions are not added to router events. A separate manual
visual observation confirms the actual chat response. Noninteractive, incomplete,
missing, failed or skipped evidence cannot produce a full PASS. Enabled indexing
also requires real embedding inference and a native LanceDB write/search probe;
this is not a full repository-indexing workload test.

The LoKiEnte Output channel merges available managed VS Code/Kilo logs, router
events, controller logs, local tool events and LM Studio server logs with source
and severity. Health checks report connectivity, not inference success. Tests
exercise redaction, bounded log replay, UTF-8 splits, rotation, HTTP failure and
recovery, malformed/oversized data, router nonce correlation, interrupted streams,
actual native subprocess deadlines and inherited output pipes. Startup UI unit
tests simulate VS Code; they are not live-host evidence.

Relevant suites: Test-ToolchainAcceptance.mjs, Test-ToolchainDiagnostics.mjs,
Test-RouterEvidence.mjs, Test-ToolchainNative.ps1, Test-ToolchainPolicy.ps1,
Test-ToolchainProvisioning.ps1, Test-VsCodeStartup.mjs, Test-VsCodeProfile.ps1,
Test-RouterLifecycle.ps1, Test-RipgrepIntegration.ps1 and Test-SelectionIntegration.ps1.
The installed live test is app/Test-Toolchain.ps1. Since build 2026.11.27.4 the
installed helper starts it in an ordinary window; vscode-tests/toolchain.cjs is
only the legacy development-host entry. Reports remain local under diagnostics/toolchain.

Local validation on 2026-11-27: the combined nine-suite JavaScript run passed
61 cases. The final startup-specific run additionally checks the sidebar-focus
deadline (11 cases). Acceptance policy/preparation passed 21 checks, provisioning
skip/report integration 13, native/config/LM Studio log wrappers 7, VSIX/profile
packaging 36 and router lifecycle 18. The Windows PowerShell 5.1 audit passed
51 checks; native model-command failure tests passed 25. Settings preservation,
selection/search integration, indexing policy/launch, CLI resolution, workflow
discovery, workspace guides and localization also passed. Kilo-import junction
preflight is BLOCKED by Windows access denial, not passed. The installer payload
is compared byte-for-byte with every package source and both public sources and
decoded payload are scanned with Gitleaks; these checks do not establish inference.

Target acceptance is still UNVERIFIED in this development environment: there is
no managed D:\LoKi installation/Kilo runtime here. An isolated real desktop-host
launch attempt produced no Extension Host report before its deadline; it is not
counted as passed. The affected installation on the other PC must run the new
installer/test and produce its own report. The existing bootstrap and Kilo-import junction tests
are blocked here by Windows junction-creation access denial; that check
was not weakened or declared passed.

## Bounded model switching and actionable errors - package 2026.11.27.1

The original native-command implementation was reproduced returning after
12.75 seconds despite a five-second deadline: a child inherited its output
handles after the CLI process exited. Output draining now shares the command
deadline and uses cancellable reads. Status/catalog queries and memory estimates
are limited to 60 seconds; actual model loads retain 900 seconds. An uncertain
load timeout blocks further router switches until a deliberate restart.

Regression suites exercise real subprocesses, inherited output handles, the
PowerShell controller, loopback HTTP, failure reports, aliases and installation
paths with spaces. LM Studio/GPU boundaries in lifecycle tests are simulated.
Unsupported architecture, memory refusal and other load failures remain distinct;
failed profiles require all chat/tool smoke checks again before verification.
Router health and metadata-only events expose loading, generation and errors.
Private exception details stay in the local controller report.

Relevant suites: Test-ModelLoadFailures.ps1, Test-ModelPool.ps1,
Test-SingleModelFit.ps1, Test-LmsCliCompatibility.ps1, Test-PartialGpuOffload.ps1,
Test-ModelVariants.ps1, Test-ManualModels.ps1, Test-Embedding.ps1,
Test-RouterLifecycle.ps1, Test-ModelAction.ps1, Test-ProvisionSettings.ps1,
Test-Localization.ps1, Test-ModelRouter.mjs and Test-EmbeddingRouter.mjs.
The manual-model suite previously assumed a top-level setup assignment; it now
inspects the actual model-configuration branch. Its original failure was also
confirmed against the unchanged source.

The reported affected installation is on a different PC. Successful manual
loading there does not prove managed context/offload settings or API access.
These regressions establish the corrected waits and error handling, not the
unobserved cause or successful real-model inference on that PC. No runtime or
model selection is changed automatically by this correction.

This document preserves the validation history and its original limitations.
Older sections describe the behavior and evidence of their stated release, not
necessarily the current defaults. Current usage is documented in [README.md](README.md).

## Local 9B model in the managed Kilo IDE

On 24 November 2026 a developer entered an ordinary feature request in the Kilo Code 7.8.30 sidebar of the managed VS Code workspace. LM Studio ran Qwen3.5 9B Q4_K_M locally with a 16,384-token context. Each row is a separate chat submission. No scripted model replies were used. The task was to add HEAD support to the existing summary API, preserve GET response headers and the health endpoint, and add integration coverage.

| Request | Last observed phase | Outcome |
| --- | --- | --- |
| `09b33099` | Workflow startup | Git rejected a missing inherited configuration value. No specialist started. Fixed in [PR #13](https://github.com/mauricehuschke/LoKiEnte/pull/13). |
| `7f225dc0` | `shadow-preparer` | The agent inspected the application and returned malformed JSON. The runner stopped before any write. [PR #14](https://github.com/mauricehuschke/LoKiEnte/pull/14) added a single read-only retry. |
| `6b370348` | `shadow-architect` | The retry produced a contract and an independent agent approved it. The planning prompt then named a missing AGENTS.md. The architect returned a plan, but its failed file read invalidated the phase. No implementation or feature tests ran. |
| `fd50cc55` | `shadow-preparer` (retry) | With the updated planning prompt installed, neither preparation attempt delivered an accepted contract. The runner stopped at the retry with zero feature checks executed. The working tree stayed clean. |

The independent baseline probe returned 405 for HEAD and 200 for GET. All four native sessions ended in `NOT_VERIFIED`. The furthest reached an approved contract and the architecture phase. The [separate successful reference run](https://github.com/mauricehuschke/LoKiEnte/blob/main/examples/support-board/head-verification.json) used scripted role replies, real Git checks and loopback HTTP tests. Six of eight tests passed before implementation and all eight passed afterwards. The [tour](https://lokiente.dev/#in-action) labels the two outcomes separately.

## Optional indexing start policy — package 2026.11.19.1

Indexing now defaults to Off, including existing projects and installations.
Provisioning offers Off, OnDemand and Automatic; an explicit `-IndexingMode`
skips the menu. OnDemand prepares dependencies without loading embeddings and
asks at each launcher start (default No). Automatic checks embeddings at setup
and launch, then respects Kilo's one-time project consent. Failed readiness keeps
Kilo indexing disabled for that launch. No internal VS Code consent database is
modified. See [README.md](README.md) for commands and session restart requirements.

Regression evidence:

- Indexing policy/migration: 32 checks; actual launcher configuration path: 8;
  model-selection setup integration: 5; CPU embedding and safe disable/unload: 47.
  Coverage includes legacy defaults, preserving consent while disabling the global
  indexer, no embedding initialization/download in Off, OnDemand deferral, explicit
  launch opt-in, failed readiness and refusing to unload busy or ambiguous models.
- The actual Kilo 7.8.30 indexer remained Disabled with zero embedding requests
  even after project consent was explicitly enabled against a synthetic backend.
  Its actual effective-config verifier accepted the complete generated Off profile
  without LanceDB installed. This verifies disabling; it is not a real-model
  inference or retrieval-quality result.
- All 33 Node router/startup/sync tests passed. The full 54-check reviewed workflow
  passed with real processes/Git and synthetic agent responses. Model pool (44),
  partial offload (8), router lifecycle (18), provisioning settings (6), workspace
  migration (14), localization (28), start commands (7), ripgrep setup (7), workflow
  discovery (13) and tool-import preflight (18) passed.
- Bootstrap/handoff: 42 checks; installation-location migration and audit each
  passed 51 checks under Windows PowerShell 5.1. No real application installation,
  model download or GPU inference is performed by these regression fixtures.

Target acceptance remains pending: close all LoKiEnte windows, reprovision the
existing installation, then check Off, OnDemand No/Yes and Automatic on a small
consented project. Confirm that Off starts without IDX errors or an embedding
load, OnDemand No stays inactive, and an enabled run reaches Complete when RAM
and LM Studio are ready. Existing extension-only sync and project quality checks
must continue to work. Main, releases and platform branches are unchanged.

## Conservative CPU embedding load — package 2026.11.18.26

The target report identified an embedding load blocked by LOW estimate confidence,
with no reported guardrail approval. The previous combined error could misleadingly
suggest a measured RAM shortage. The regression now covers that input with a
conservative budget and unchanged reserve, followed by actual load and inference
boundaries. The policy applies only to the hash-verified CPU embedding model.

The embedding suite passed 44 checks, including malformed estimates, colored/wrapped
CLI output, insufficient reserve, explicit guardrail denial, actual load rejection,
post-load and post-inference RAM pressure, and rollback restrictions for busy,
substituted and duplicate instances. Existing model-pool (44), partial-offload (8),
router-lifecycle (18) and selection-integration (3) regressions also passed.
LM Studio, model inference and memory measurements are mocked in these tests;
the actual target-machine indexing result still requires acceptance. The user
confirmed extension-only sync works; main and the published release remain unchanged.

## Embedding compatibility and extension-only sync — package 2026.11.18.25

This candidate is isolated from the stable release. The new embedding router and
sync-guide tests, together with the existing model-router and startup tests, passed
all 33 Node tests. PowerShell regressions cover embedding readiness and diagnostics,
router replacement, profile preservation, provisioning settings, launcher commands,
project selection, workspace migration, model pools and partial GPU offload.
All 14 selected PowerShell suites passed 334 checks, including the complete
54-check quality workflow, bootstrap (42), localization (28), entry scripts (4)
and installation-location migration under Windows PowerShell 5.1 (51). The tests
use synthetic agent responses and do not install applications or download models.
The installer contains all 98 source files byte-for-byte with a matching checksum.
Syntax checks passed for 67 PowerShell files, 14 Node files and the Python builder;
72 local Markdown links, two JSON files and six JSON examples were validated.

The actual Kilo 7.8.30 indexer reproduced the reported initialization message when
a synthetic local backend rejected `dimensions`. The same indexer reached Complete
through the new route, using real LanceDB 0.26.2 and synthetic 768-dimensional
embeddings. A direct backend accepting the field also completed. This demonstrates
the compatibility fix; it does not establish the cause on a machine without logs
or validate semantic retrieval quality with a real model.

The packaged startup helper 0.1.2 was installed and activated in an isolated
VS Code 1.146.0 profile with Kilo 7.8.30. Both LoKiEnte commands, the supported sync
configuration command and Kilo focus command were available, Kilo was active and
the managed AI visibility setting remained enabled. No signed-in account was used.
The helper opens the official checklist; the user must select Extensions only and
apply it. Tests verify guidance and failure handling, not a fictitious automatic
category change. Existing local preferences and remote account data are preserved.

Target-machine installation, real LM Studio embeddings/GPU inference, project-index
completion and signed-in extension-only synchronization remain acceptance checks.
Neither a successful preflight nor an opened sync dialog proves those outcomes.

## English defaults and German documentation — package 2026.11.18.22

40 independent PowerShell/Node suites passed after the language update. The complete
quality workflow passed all 54 checks; bootstrap passed 42, including the Windows
PowerShell 5.1 handoff. Agent responses and GPU/LM Studio boundaries remain synthetic;
these results do not replace target-machine installation, inference or GUI acceptance.

`tests/Test-Localization.ps1` adds 28 checks covering English defaults, German
companions, deployed language links, legacy task/folder migration, preservation of
custom tasks/settings/folders/guides, and Welcome README migration with backups.
Only an unchanged bundled German Welcome README is replaced by English. Customized
guides, example code and Git HEAD remain unchanged; missing German companions are added.

The active agent configuration references only the English rules. German rules and
task/Welcome templates remain readable alongside them. Provisioning menus, messages,
diagnostics and workflow status are English; native operating-system and third-party
output can still follow their own locale. No runtime language switch was added.

Authentication failures now carry a language-independent error marker. The 24-check
embedding suite includes HTTP 401/403 through the actual API wrapper and verifies
that authentication remains a blocking error without exposing response content.
The concurrent-file-publication regression checks the native I/O exception type
instead of a localized Windows message. Model selection passed 28 checks.

Additional validation: 65 PowerShell files and 9 Node files parsed successfully;
the Python builder parsed; all 16 public provisioning parameters are documented.
All 20 Markdown files form 10 adjacent language pairs; local links and six JSON
examples passed validation. Non-string PowerShell token changes are confined to
template loading, bilingual migration and the authentication marker.

The rebuilt standalone installer contains 86 files, compared byte-for-byte with
the source package, with matching SHA-256. Gitleaks and supplementary scans of
current files and the decoded payload found no credentials or private identifiers.
This statement covers file content, not a rewrite of historical Git author metadata.

## LoKiEnte logo and vendor-neutral naming — package 2026.11.18.21

39 independent PowerShell/Node test suites passed, covering bootstrap including
Windows PowerShell 5.1, Welcome, models, updates and the Kilo-chat-to-runner path
with synthetic model responses. Updates retain the saved API-token environment
variable name.

The new Windows `tests/Test-LauncherIcon.ps1` covers eight aspects: ICO sizes,
Windows decoding, saved shortcut properties, creation, repeated updates and
backup/renaming of matching old shortcuts. A shortcut with different launch
arguments remains. All shortcuts are created in temporary directories; the real
desktop is not modified. Six further checks confirm preservation of custom VS Code
settings, backups and customized terminal profiles when renaming the managed profile.
The PNG frames of all seven ICO sizes and exact byte equality between embedded
payload and source package were also checked.

Current files, images, extracted payload and historical content were inspected with
Gitleaks and additional private-identifier checks. No credentials or private
identifiers were found in the current files. A file-content scan does not replace
inspection of Git-history author metadata.

The title and visible messages use LoKiEnte. Vendor-specific hardware assumptions
were removed from descriptions; technical identifiers and existing paths remain
update-compatible. The package targets Windows x64 with its existing NVIDIA checks;
it is not a Linux/macOS installer. These regressions do not establish a fresh
installation or real model inference on additional hardware.

## Full package review — package 2026.11.18.20

The rerun covered all independent existing PowerShell and Node suites: bootstrap/
Windows PowerShell 5.1, selection, memory limits, router, dependencies, Kilo
configuration, complete quality workflow and chat-to-runner integration.
`Test-CoderWorkflow` aliases QualityWorkflow and is not counted twice.

Result: 38 independent suites passed. An outdated ripgrep setup harness was extended
for the new setup boundaries and rerun successfully; real registry/Welcome paths
have their own tests. The complete quality workflow passed all 54 checks.

Additional checks covered custom VS Code settings/terminal profiles during managed
updates (4), launch helpers with an explicit update target and literal paths (4),
and Welcome creation/retry after a simulated Git failure/preservation of edited
examples (14). Welcome publishes only a fully initialized Git repository. Git
redirections stop before file writes. Failed initializations remain in separate
diagnostic directories and do not block retrying the normal destination.

Custom checks, tasks and unmanaged settings remain. Managed agent configuration,
LoKiEnte tasks and designated profile settings are intentionally updated to the
package version, with backups. Unreachable projects remain registered and produce
warnings. Approved dependencies are updated; newer versions are not downgraded.

The installer ZIP payload and SHA-256 are compared against every source file. The
former separate ZIP is archived and not used by the installer. Models, installations
and user projects were not changed for these tests. Installation/model boundaries
are simulated; Git, Node, PowerShell and local HTTP processes actually run. Real
GPU/GUI acceptance uses the Welcome request on the target Windows PC.

## Automatic tasks and visible workflow — package 2026.11.18.18

New or extended checks:

- `tests/Test-TaskPreparation.ps1`: real temporary Git projects; candidate detection
  without executing project tools; new/existing check catalogues, task-specific
  renewal, backups, custom fields/commands, manual provenance conflicts, persistent
  boundaries and concurrent edits.
- `node tests/Test-TaskPreparation.mjs`: a real Node test producing JUnit, fixed
  arguments, path boundaries, missing frameworks, Jest assertion conversion and
  exact Playwright file filters for Windows and normalized paths.
- `node tests/Test-WorkflowTools.mjs`: local Kilo tools/background jobs; project
  binding, status, process boundaries, cancellation and failure paths.
- `tests/Test-KiloWorkflowEndToEnd.ps1`: tool request through bridge, background
  process and real runner through automatic configuration, eight separate agent
  roles and real red/green Node reports. Agent responses are synthetic; this tests
  the complete wiring.
- `tests/Test-WorkspaceGuide.ps1`: automatic tasks/current guides for new and
  existing registrations; preservation of custom tasks, commands and task files.
- `tests/Test-QualityWorkflow.ps1`: test authors, frozen tests and independent
  acceptance gates. Synthetic agent responses test control logic, not model quality.
- `tests/Test-WorkflowProgress.ps1`: output before process exit, simultaneous stderr
  reading, timeout, termination after callback failure and bounded events.
- `tests/Test-KiloWorkflowDiscovery.ps1`: tool registration, schemas and role-based
  permissions without inference; failures remain closed.
- `tests/Test-KiloToolImportPreflight.ps1`: detect foreign custom tools and altered/
  linked shims before import without modifying user files.

The following groups passed for this version:

| Suite | Passed |
|---|---:|
| Complete quality workflow with automatic preparation | 54 |
| Preparation / fixed framework adapters | 27 / 11 |
| Chat tools and worker / complete bridge-runner workflow | 12 / 14 |
| Progress stream / Kilo registry / import preflight | 9 / 13 / 18 |
| Acceptance contract and structured reports | 27 |
| Workspace/project migration | 12 |
| Kilo metadata / launch commands | 17 / 5 |
| Project selection / setup integration | 14 / 3 |
| Bootstrap including Windows PowerShell 5.1 and junction checks | 42 |

PowerShell/Node syntax checks passed too. Official Kilo CLI 7.8.30 loaded all four
tools with the generated configuration: available to main chat, denied to the
implementer. Complete effective configuration was checked without inference. An
independent code review found a duplicate-worker locking defect and missing model
information in status; both were corrected and covered by regressions.

Older counts below refer to earlier revisions. The complete bridge/runner test
passed 14 groups. Local framework adapters are testable without downloads. The Node
run uses real assertions; Jest is checked with representative assertion reports.
Vitest, Playwright and pytest additionally require a real project run.

Target-machine acceptance after reprovisioning:

1. Open a new and an existing registered Git project through the launcher; verify
   preservation of custom VS Code tasks and checks.
2. Enter a small request directly in `shadow-chat` without editing `task.md` or
   `checks.json`. Observe `loki_start`, preparation, independent preparation review
   and subsequent quality phases.
3. Check actual agent roles, requested role models and phases in `loki_status` and
   `LOKI-STATUS.md`. `loki_details` must refer to the matching report. External
   runner phases are not assumed to appear as native task-child sessions.
4. Submit a second request: new criteria/file paths, preserved custom checks and
   backed-up previous state must be inspectable.
5. In a separate trial, use an unclear request or missing test adapter: expect
   specific `NEEDS_INPUT` and no writing implementation phase.
6. Explicitly cancel an active trial and wait for `CANCELLED`. Source changes remain
   for diff review. `WORKER_UNRESPONSIVE` does not establish termination: after
   30 seconds without startup or 120 seconds without heartbeat, stop polling,
   inspect logs/processes and do not remove the lock without verification.

These steps do not replace functional acceptance or testing with real models,
the installed Kilo extension and target hardware.

## Quality workflow — package 2026.11.18.17

New executable checks:

- `tests/Test-AcceptancePolicy.ps1`: fixed criteria, concrete case mappings, JSON/
  JUnit, real Node JUnit, empty/skipped/missing cases, unexpected baseline failures,
  duplicate IDs and XML entities.
- `tests/Test-QualityWorkflow.ps1`, also accessible through `Test-CoderWorkflow.ps1`:
  real repositories/processes/assertions before and after implementation; controlled
  synthetic agent responses. Covers test author/review, High/Fast, write boundaries,
  frozen tests, fresh sessions, fixed criteria, mandatory security/integration,
  later risk escalation and invalid reports.
- `tests/Test-WorkspaceGuide.ps1`: new/existing workspaces, migration, custom
  commands and repeatable guide updates.

These tests do not turn simulated model/GUI behavior into hardware acceptance.
Run a small task with real models after provisioning. Following sections record
earlier test states and their original limits.

## Provisioning and updates — package 2026.11.17.16

Workspace migration tests cover a new directory, an existing registration, custom
settings/tasks and a temporarily unreachable registration. Version tests simulate
WinGet/npm and verify exact identity, approval, verification and preservation of
already newer releases. Real installation and the first Kilo run remain separate
acceptance steps on the Windows PC.

## Quality checks — package 2026.11.17.15

Windows tests use real Git, PowerShell and separate processes with synthetic agent
responses. They cover lock conflicts, write scope, no forwarding of a test secret
through an environment variable, and a check that fails before the fix and passes
afterwards. Model tests simulate memory and LM Studio responses. Router lifecycle
checks startup/reuse after a changed memory estimate over real loopback HTTP.

## Accept semantic search on the Windows PC

1. From the installation root in PowerShell 7, run `./app/New-ShadowIndexProbe.ps1`.
   It creates synthetic files only, under `diagnostics`, and prints the directory
   plus expected matches.
2. Open the directory through the desktop shortcut, enable local indexing for it
   in Kilo and wait for **Complete**.
3. Ask Kilo to use only `semantic_search` for “When should we order more stock?”
   Tool output must include `stock.ts` and the printed positive marker. A chat
   assertion or ordinary file-search match is not evidence.
4. Use the same tool separately for “lunar telescope green comet” and “desert weather
   station wind speed”. Neither ignored file nor its marker may appear in any tool
   output. Compare with PowerShell's output without copying markers into chat.
5. If exclusions fail, do not yet index real projects with sensitive files. Inspect
   ignore rules/the project's actual index and repeat with a new probe directory.

The provisioning report establishes the embedding endpoint. Search/exclusion
acceptance must happen in the actually installed Kilo interface.

## Launch menu — package 2026.11.17.14

Before model startup, the launcher offers known projects, another existing directory
and cancellation. Explicit `-ProjectPath` bypasses the menu. The shortcut passes
`-PauseOnError`.

Executed on Windows with PowerShell 7:

- `tests/Test-ProjectSelection.ps1`: 14 checks, including registration/reselection,
  Unicode/special characters, invalid input, unreachable folders, preservation of
  project files and launcher cancellation.
- `tests/Test-StartCommand.ps1`: 5 checks.
- `tests/Test-WorkspaceGuide.ps1`: 4 checks.
- `tests/Test-Bootstrap.ps1`: 39 checks, including native Windows junctions and
  audit handoff under Windows PowerShell 5.1.

Cancellation tests use inert runtime modules; they start neither models nor VS Code.
Desktop shortcut, GPU and complete startup still require target-machine verification.
The historical reports below do not replace it.

## Memory fit as a warning — 2026.11.17.13

In this historical release, an unproven LoKiEnte memory fit led to an explicitly
announced loading attempt without disabling LM Studio guardrails. If rejected,
model files remained and provisioning ended with `PROVISIONED_WITH_WARNINGS` and
exit 0. Unverified profiles were not reported as passed; a later request retried
loading and tests. Current opt-in behavior is described in the current README.

Regressions simulate insufficient memory, accepted/rejected loads, later recovery,
router failures, Single mode and the CPU embedding model. They do not establish
actual memory usage or LM Studio behavior on the target PC.

## Kilo extension 7.8.30 — 2026.11.17.12

The isolated 7.8.30 backend was checked with four model labels and the LoKiEnte
agents. It indexed a synthetic Python file to `Complete` using LanceDB 0.26.2 and
a simulated local embedding endpoint. Separate Kilo CLI 7.8.27 passed effective
configuration/agent checks. Backend file search/listing passed with verified Windows
ripgrep. Real LM Studio inference and indexing on the target remain separate checks.

## Separate coding profiles — 2026.11.17.11

Coder High/Fast are separately selectable router profiles. Names include role and
actual model; Coder Fast tasks retain independent review and validation. The embedding
endpoint/index are separate from this selection. In an isolated test, Kilo 7.8.28's
provider API returned all four role-labeled models; selectable built-in agents were
absent while internal helpers remained. Further tests cover pool migration,
router switching and the real review workflow with synthetic model responses.
The target UI and LM Studio still require verification.

## Local CPU embeddings and index configuration — 2026.11.17.10

`Test-Embedding.ps1` simulates LM Studio boundaries to check ownership, RAM reserve,
CPU load intent, reuse, vector responses and loopback configuration. Pool lifecycle
was rerun unchanged. LanceDB 0.26.2 was installed in an isolated test directory and
its native module loaded. Effective configuration was read with the Kilo 7.8.28
VS Code backend in an isolated profile; separate CLI 7.8.27 also passed. The same
backend indexed a synthetic Python file to `Complete` with LanceDB and a simulated
local embedding endpoint. This does not establish real target-machine inference/indexing.

## LoKiEnte windows and Copilot — 2026.11.17.9

New isolated windows receive `--disable-extension` for both GitHub Copilot extensions.
Other profiles/open windows are unchanged. Argument tests cover IDs, new-window
startup and isolated paths; effective disabling requires target verification. This
change neither enables semantic indexing nor fixes an evidenced reasoning issue.

## Kilo file search and project guide — 2026.11.17.8

Official ripgrep 15.1.0's Windows x64 archive and contained `rg.exe` have separate
pinned SHA-256 checks. Setup installs only into the isolated Kilo cache and performs
real Kilo grep/listing tests through the separate CLI and extension backend. Unknown
existing executables are not overwritten.

The official archive, executable and Kilo CLI 7.8.27 were tested locally through
both the native Windows binary and npm entry point against a synthetic source file.
Extension 7.8.28 was not executed in this release's test; setup checks it on target.
`Test-WorkspaceGuide.ps1` covers the new guide and unchanged reuse of existing tasks,
checks and guides.

## PowerShell 7 launch command — 2026.11.17.7

The printed launch command uses the detected PowerShell 7, process-local
`-ExecutionPolicy Bypass` and actual registered project paths. Without a project,
it prints a placeholder. The shortcut receives the same policy option; enforced
Group Policy remains. `Test-StartCommand.ps1` covers several projects, the placeholder
and a real child process under restricted execution policy with spaces, apostrophes
and PowerShell-special characters in arguments.

## Quoted smoke-test response — 2026.11.17.6

On the Windows PC, a correct tool call was followed by `"LOCAL_TOOL_OK"` rather than
an unquoted value. Chat/tool-return validation now accepts exactly the expected
text with or without outer double quotes and optional surrounding whitespace.
Extra explanation, wrong values/case and invalid calls remain errors. HTTP regressions
cover both accepted forms and rejection of extra text/wrong tool responses.

## Smoke-test tool choice — 2026.11.17.5

Target LM Studio rejected an object `tool_choice` with HTTP 400 and confirmed the
strings `none`, `auto`, `required`. A subsequent real `required` request returned
`report_value(17)`; `none` produced the expected final response. The smoke test uses
`required` and still checks tool name, unique ID, value 17 and final response.
A local HTTP regression checks the actual JSON request and rejects wrong responses.

## Large model files — 2026.11.17.4

Disk calculations use 64-bit integers for file size, partial progress and the zero
bound. `Test-LargeModelPreflight.ps1` runs real preflight with the 9,001,753,376-byte
Qwen3-14B file, both without and with a simulated 3.5 GB partial download. It prints
the checked numbers without creating or downloading large files.

## Model selection and additive downloads — 2026.11.17.3

The catalogue contains five pinned GGUF variants and required projectors. Repository
revision, size and SHA-256 of all eight files were checked against public Hugging
Face metadata at those revisions. Suggestions use free resources and conservative
file-size heuristics, not measured quality or guaranteed memory fit.

`Test-ModelSelection.ps1` covers role selection/confirmed reruns, changed hardware,
realistic memory figures, opt-out, network failures, partial resume, integrity errors
and existing-file protection, including concurrent destination access and junctions.
`Test-SelectionIntegration.ps1` runs the real setup branch in isolation;
`Test-ModelPool.ps1` covers other-model forwarding and switching without file deletion.
A real HTTPS Range resume was checked with a 1,756-byte public file. This is neither
a long-duration/speed test nor actual LM Studio registration of a new GGUF.

Bootstrap waits for setup without a total deadline. An additional child-held lock
prevents a second run after the starter exits. Audit checks saved selections or
shows nonbinding suggestions without downloading/switching models.

## Optional CPU offload — 2026.11.17.2

`Test-PartialGpuOffload.ps1` covers explicit activation, GPU-strategy order/persistence,
unchanged defaults, context fallback, GPU/RAM reserves, guardrails and matching
estimated/requested GPU options. LM Studio/GPU boundaries are simulated; performance,
CPU offload and real inference remain target-machine checks.

## LM Studio model variants — 2026.11.17.1

CLI commit `43d4b26` reports model IDs as `path` and file paths in variant-list
`indexedModelIdentifier`. Using output supplied by the Windows PC,
`Test-ModelVariants.ps1` checks all three exact files, legacy paths and rejection
of changed/missing/ambiguous variants. Audit checks the same mapping under PS5.1/PS7.
The file/selected variant is checked before and after loading; pending ownership
records preserve variant identity. Boundaries are simulated; these package tests
performed no real inference.

## Manual-action instructions — 2026.11.16.10

Missing models and required LM Studio first-run setup produce structured stdout
instructions rather than red error output. The report stays `INCOMPLETE`, contains
`manualAction`, and exits 1. Real errors still go to stderr. Executable setup harnesses
check separate model/file/source/next-step lines, complete reports, exit codes and
output channels.

## Manual model downloads — 2026.11.16.9

In this release, setup checked all selected local files before router/model actions.
Missing files caused a controlled stop listing only missing exact files and sources,
requiring manual LM Studio downloads and a rerun with the same parameters. Pool/
Single routines were invoked with downloading disabled. `-SkipModelDownload`
remained compatible. Audit listed missing profiles and sources.

`Test-ManualModels.ps1` covers Dual with/without the optional model, partial/complete
availability, Single/`ModelKey`, ambiguity and actual setup termination with an
`INCOMPLETE` report before router/model actions. LM Studio/GPU boundaries are
simulated; no models are downloaded by the test.

## VS Code CLI path — 2026.11.16.8

Windows VS Code 1.146.0's `bin\code.cmd` references a version-dependent subdirectory.
The resolver reads only the expected single invocation, never executes the batch
file, and uses that exact `cli.js` with its associated `Code.exe`. Older unversioned
layouts and installations without a batch file but with the classic CLI path remain
supported; unknown/ambiguous paths are rejected.

Actual `--version` was run against installed VS Code 1.146.0. Tests additionally
cover synthetic old/new layouts, malformed/ambiguous batch files, missing CLI files,
argument forwarding and read-only audit. No extensions were installed or personal
VS Code settings changed. That version's `--locate-extension` returned no path, so
bundled Kilo discovery uses `--list-extensions --show-versions` plus matching manifests
in the isolated directory. Ambiguity and missing binaries are rejected.

## Selection with an existing destination — 2026.11.16.7

The menu recognizes a valid destination identity and recommends option 1 without
claiming completed migration/provisioning. Option 3 checks identities/names before
confirmation; conflicts return to selection rather than merging/overwriting. Copy
also checks before publication, including conflicts arising after the menu.

## Kilo help output — 2026.11.16.6

On the Windows PC, redirected `kilo run --help` exited 0 with empty stdout and full
help on stderr. Setup now reads both while still requiring a successful exit and
all options. `Test-KiloHelp.ps1` covers stdout/stderr/mixed output, missing options,
nonzero exits and installed-CLI reuse without npm. A real child process emits help
on stderr too.

## NTFS copy verification — 2026.11.16.5

A real NTFS hard link reproduced stale directory size/time after writing through
another name while direct access returned current data. Copy verification now
refreshes metadata before inventory and final comparison.

`Test-InstallationLocation.ps1` adds four checks: successful copy despite stale
directory metadata, identical content, rejection of real changes with a concrete
path, and staging cleanup without modifying target files or restoring source data.
Tests use real temporary hard links and deliberately modify the source before the
final comparison.

## CLI compatibility and empty model lists — 2026.11.16.4

Vendor source for CLI commit `43d4b26` confirms hidden `--exact`/`--local` options.
Where needed, compatibility uses the controlled missing-path error, additionally
guarded by `--estimate-only`. Safety options remain in actual load commands.

- `Test-Audit.ps1`: 41 checks each under Windows PowerShell 5.1 and PS7, including
  hidden/missing options, unexpected probe success, counts for zero/one/two models
  and rejection of malformed JSON shapes.
- `Test-LmsCliCompatibility.ps1`: 16 checks for native exit codes, expected errors,
  model lists and unchanged server-status objects.
- `Test-ModelPool.ps1`: 30 checks; successful hidden-option setup and stopping before
  downloads/inference when support is actually missing.

CLI output/GPU/LM Studio are simulated; native child processes, JSON conversion and
file access are real. Rerun updated `-AuditOnly` on target. No real model was loaded.

## Directory selection and copying — 2026.11.16.3

`Test-InstallationLocation.ps1` under PS7/Windows PowerShell 5.1 covers PS1 directory
rather than terminal cwd, selection, confirmation only with `y`, no writing/installing
before confirmation, noninteractive cancellation and prompt-free audit. Copy tests
cover unchanged sources/application settings/model state, rewritten managed paths,
JSON array preservation, locks/active processes, conflicts, links and rollback of
partially published copies. All copies use temporary data.

From the chosen root:

```powershell
pwsh -NoProfile -File ".\app\tests\Test-InstallationLocation.ps1" -BootstrapPath ".\Provision-LoKiEnte.ps1"
powershell -NoProfile -File ".\app\tests\Test-InstallationLocation.ps1" -BootstrapPath ".\Provision-LoKiEnte.ps1"
```

## Manual LM Studio first run — 2026.11.16.2

`Test-LmStudioInitialization.ps1` covers forwarding an existing CLI, missing/empty
resolution and corrupt home configuration. An isolated child executes the real
setup section from CLI checks through error handling: a missing CLI exits 1 with
a saved `INCOMPLETE` report and instructions. App startup, polling and model/router
actions must not execute. No real LM Studio app or installer runs.

## Repair release 2026.11.16.1

These repairs supplement the prior release documented below. Tests used Windows,
PowerShell 7.6.10 and Windows PowerShell 5.1.26100.9818. No applications were installed
and no real models loaded/unloaded. GPU/LM Studio/public HTTP boundaries are simulated;
local HTTP, file access, processes and timeouts really run.

Bundled checks under `app\tests` after extraction:

| Test | Coverage |
|---|---|
| `Test-KiloMetadata.ps1` | String/array/object responses, missing/ambiguous data, prerelease/build versions, stopping before installation writes. |
| `Test-ModelPool.ps1` | Existing 22 pool checks plus 6 recovery checks: load intent, REST failure after loading, mismatched files, reuse and persisted ownership. |
| `Test-RouterLifecycle.ps1` | 17 checks with real Node processes, including HTTP 503 identity, busy-router protection and authenticated shutdown. |
| `Test-Audit.ps1` | Report/aggregation, hardware/model options, missing downloads, state/locks, token redaction, no provisioning calls, real timeouts and HTTP/redirect behavior under PS5.1/PS7. |
| `Test-Bootstrap.ps1` | 35 checks: arguments, extraction, backups, hashes, invalid paths, PS5.1 audit handoff, structured audit errors, timeouts and exit codes. |

From the chosen root after extraction, explicitly reference the updated PS1:

```powershell
pwsh -NoProfile -File ".\app\tests\Test-KiloMetadata.ps1"
pwsh -NoProfile -File ".\app\tests\Test-ModelPool.ps1"
pwsh -NoProfile -File ".\app\tests\Test-RouterLifecycle.ps1"
pwsh -NoProfile -File ".\app\tests\Test-Audit.ps1" -BootstrapPath "C:\Downloads\Provision-LoKiEnte.ps1"
powershell -NoProfile -File ".\app\tests\Test-Audit.ps1" -BootstrapPath "C:\Downloads\Provision-LoKiEnte.ps1"
pwsh -NoProfile -File ".\app\tests\Test-Bootstrap.ps1" -BootstrapPath "C:\Downloads\Provision-LoKiEnte.ps1"
```

These tests do not check target-installed LM Studio/Kilo or its real GPU. Full
installation and initial GUI/agent use remain necessary target acceptance.

## Historical report for the earlier release

The following results/lists belong to the prior release. Its complete test collection
was in the old separate ZIP, not the current repair-test scope listed above.

Recorded 13 November 2026 (UTC), package 2026.11.14.1. Tests ran on Debian Linux with
portable PowerShell 7.6.6 verified against the official SHA-256. Real Kilo checks
used `@kilocode/cli` 7.8.27 in a separate test directory. These test tools are not
part of target-machine installation.

### Result

All checks below passed. This confirms the exercised script logic, configuration
and failure handling, not a full Windows installation or model inference on the
target GPU. Actual provisioning requires chat/tool smoke tests. First GUI use and
a small real project task remain target acceptance steps.

| Check | Scope | Result |
|---|---|---|
| PowerShell syntax | Package parsing with PowerShell 7.6.6 | No syntax errors |
| Bootstrap/PowerShell handoff | 32 cases with real temporary files/processes | Passed |
| Native processes/managed files | 9 named cases | Passed |
| Review gate | 19 cases with real temporary Git repositories | Passed |
| Complete task workflow | 8 scenarios with real processes and synthetic agents | Passed |
| Existing projects/workspaces | 5 preservation/repetition conditions | Passed |
| Real Kilo configuration | Actual parser/effective configuration, 21 declared agents | Passed |
| Real local Kilo API connection | Without token and with test token against local HTTP | Both passed |
| LM Studio control flow | Mocked initial install, memory fallback, reuse/failures | Passed |

### Extension to multiple local models

The multi-model release adds an explicit pool, local HTTP router and role-specific
Kilo models to the previously tested single-model variant. It also had no real GPU run.

| Extension check | Scope | Result |
|---|---|---|
| Pool/ownership register | 22 targeted cases, real PowerShell/file locks, simulated LM/GPU | Passed |
| HTTP/SSE router | 23 cases with real local connections/processes | Passed |
| Router start/reuse | 15 conditions with real Node/HTTP | Passed |
| Multi-model configuration | 22 conditions, including real CLI/full config verification | Passed |
| Role-aware task runner | 2 complete scenarios with different model arguments/context limits | Passed |
| Real Kilo CLI through shipped router | 5 scenarios: coder, reviewer, small chat, GPT-OSS-style reasoning/tool round trip, native subagent delegation | Passed |

The last test uses **actual Kilo CLI 7.8.27 and the shipped router**, backed by a
synthetic LM endpoint and simulated controller. It establishes that coder → review
subagent → coder requests different routes, preserves tool-call data and carries
reasoning through a tool round trip. It does not establish intelligence or GPU behavior.

Qwen metadata uses `reasoning_content`; GPT-OSS uses LM Studio's documented
`reasoning`. Both were checked with real SDK requests and synthetic responses.
Actual target model templates/output formats still need functional verification.

### Covered multi-model failures

The router accepts only provisioned aliases/local endpoints, preserves fragmented
SSE tool arguments and serializes requests until generation ends. Redirects are
rejected. Malformed responses, incomplete streams, wrong controller results and
unknown models fail. Queue/load/generation timeouts and client cancellation are
tested. Ambiguous controller timeout blocks further switches rather than overtaking
a possibly active load.

Lifecycle checks confirm reuse of a matching busy router without a model switch.
Foreign services and busy routers with differing configuration remain. Only a
definitely self-started process that never becomes ready is terminated on failure.

The controller protects foreign/active models, checks ID/path before every owned
unload, limits inference to one slot and shares the tested minimum context. An
ambiguous legacy v1 instance is conservatively not adopted. Additional files are
reused on rerun.

### Additional executable tests

- `tests/Test-ModelPool.ps1`
- `tests/Test-ModelRouter.mjs`
- `tests/Test-RouterLifecycle.ps1`
- `tests/Test-MultiModelConfiguration.ps1`
- `tests/Test-MultiModelRunner.ps1`
- `tests/Test-MultiModelKilo.js` and `Prepare-MultiModelProbe.ps1`

Run the router test from the extracted package with `node tests/Test-ModelRouter.mjs`.
Real Kilo tests require explicit paths to PowerShell and the Kilo test installation;
those test tools are not bundled.

### Bootstrap and error propagation

32 checks established complete ZIP preflight, unchanged reruns, correct backups,
SHA-256 checks, literal arguments and JSON handoff. Path traversal, duplicate targets,
file/directory collisions and reparse links in target/backup directories are rejected.
Inventory with simulated CIM responses created no installation directory.

A real child-process test initially found a lost inner setup exit code. Handoff now
propagates it; tests for 0 and 23 pass. Another test reproduced following an existing
link outside the root; complete preflight now prevents it. Native Windows junctions
and Windows PowerShell 5.1 were not executed in this historical Linux test.

### Processes and existing files

The actual process helper preserves empty arguments, spaces, quotes, Unicode,
newlines and shell-special characters. stderr with exit 0 remains successful.
Nonzero exit fails or is returned unchanged when explicitly allowed. Both streams
are read concurrently; tests used 200 KB on each. Timeout terminates an overlong
process. `.cmd`, `.bat` and `.ps1` are not launched as if native executables.

Changed managed files are backed up. Different existing content is not overwritten
without a backup target. Unchanged reruns neither rewrite nor add backups. Workspace
tests preserve project source, `AGENTS.md`, VS Code settings, custom tasks/check
commands and existing registrations when another project is added.

### Review and validation

A positive control produced `VERIFIED`, exit 0. The gate denied it for missing,
failed or cancelled checks, failed implementation, specialist tool errors, shared
reviewer sessions, stale fingerprints, unresolved findings and `FAIL`/`BLOCKED`.

Parsers reject tool output masquerading as approval, incomplete JSON, plain “PASS”,
an earlier rather than final response, wrong role/fingerprint and invalid session
IDs. Event-stream errors prevent later apparent approval. The validator must name
every executed check.

Fingerprints change for tracked files, Git index and nonignored untracked files.
Tests explicitly cover different index content despite identical worktree/status
output. Ignored files are intentionally excluded and the report states this limit;
`node_modules`, generated files and local environment files are not represented as
reviewed source.

Actual process results:

| Scenario | Status | Exit code |
|---|---|---:|
| Valid separate approvals and passing check | `VERIFIED` | 0 |
| No checks configured | `REVIEWED_UNVALIDATED` | 2 |
| Check failed | `NOT_VERIFIED` | 1 |
| Implementation process failed | `NOT_VERIFIED` | 1 |
| Delegated specialist reports tool error | `NOT_VERIFIED` | 1 |
| Reviewer uses stale fingerprint | `NOT_VERIFIED` | 1 |
| Source changes during verification | `NOT_VERIFIED` | 1 |
| Roles reuse the same session | `NOT_VERIFIED` | 1 |

Agent responses are synthetic; this tests external coordination, not model quality.

### Actual Kilo configuration and authentication

Real Kilo accepted generated configuration. Effective values matched the local
provider, selected model, 32768 context tokens and agent permissions. Full global/
agent permission comparison passed. The generator rejected a nonlocal API endpoint.

A test HTTP server bound only to `127.0.0.1`. Real Kilo called `/v1/chat/completions`
and returned its control response. Without a token, no API-key field was stored.
An obviously synthetic token produced the expected Bearer header; the server would
reject a missing/wrong token. Configuration stored only an environment-variable
reference. Linux could not faithfully test Windows-specific access to variables
set only in the user environment.

Tests use `KILO_TELEMETRY_LEVEL=off` and `experimental.openTelemetry=false`, also
shipped in configuration. This does not guarantee that all installed programs avoid
network activity; package/model downloads and public metadata requests are separate.

Three settings for automatic inline suggestions, their hotkey and chat autocomplete
were checked against the official manifest and set false in the managed profile/
workspaces. The separate autocomplete provider is therefore outside local chat
routing. The real GUI was not run; manual commands/user changes remain possible.

### LM Studio

Runtime contract tests simulate CLI/API responses. They cover empty first install,
one-time runtime/model download, controlled 32K→16K fallback, matching-instance reuse,
public-listener rejection, foreign-model preservation and wrong tool arguments.
No automatic unloading of foreign models was observed.

### Still requiring the actual Windows PC in that release

Windows PowerShell 5.1/ISE, WinGet, installers/UAC, shortcuts, GUI and NVIDIA GPU
had not been run under Windows in this historical test. Bootstrap was checked for
5.1-compatible constructs; parsing with PS7 does not replace execution on PS5.1.

Model quality, actual RAM/VRAM, speed and long-task reliability are not established.
Readiness requires a passing control response, real structured tool call and correct
handling of its return. A later `VERIFIED` receipt covers captured source/configured
checks, not universal correctness.

## Test files

Current executable tests are under `tests/`. Files mentioned in historical sections
may belong to earlier releases. Synthetic servers/agents do not establish real
model behavior on the target PC.

Vendor sources for telemetry and the checked event format:

- https://github.com/Kilo-Org/kilocode/blob/main/packages/kilo-telemetry/src/telemetry.ts
- https://github.com/Kilo-Org/kilocode/blob/main/packages/kilo-telemetry/src/client.ts
- https://kilo.ai/docs/code-with-ai/platforms/cli
- https://github.com/Kilo-Org/kilocode/blob/main/packages/opencode/src/cli/cmd/run.ts

## Repeat checks locally

From the repository root with PowerShell 7, Node and Git:

```powershell
pwsh -NoProfile -File .\Quellpaket\tests\Test-Bootstrap.ps1 -BootstrapPath .\Provision-LoKiEnte.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-CoderWorkflow.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-ProjectSelection.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-WorkspaceGuide.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-DependencyUpdates.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-RouterLifecycle.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-ModelPool.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-SingleModelFit.ps1
pwsh -NoProfile -File .\Quellpaket\tests\Test-Embedding.ps1
node .\Quellpaket\tests\Test-ModelRouter.mjs
```

Also run a small real coding request and the semantic-search probe after provisioning.

## Welcome project — package 2026.11.18.19

`Test-WelcomeProject.ps1`: 11 checks passed using real Git and Node. Coverage: clean
initial commit without remote, reproducible calculation bug, automatic Node-JUnit
detection, preservation of modified files/HEAD during updates, fresh examples without
resetting the old one, both registrations, and rejection of an unknown existing
directory. `Test-SelectionIntegration.ps1`: 3 setup integration checks passed.
All 16 public bootstrap parameters were compared with the README table; PowerShell
syntax passed. Users run the real-model trial in Welcome after provisioning.

## Managed VS Code startup and Settings Sync — 2026.11.18.24

The profile migration tests cover new installations, existing personal preferences,
custom terminal profiles, backups, repeated provisioning, malformed input and
preservation of unrelated profiles. New tests verify 29 profile/VSIX assertions
and ten startup scenarios, including missing Kilo, activation failure, an explicit
startup opt-out, disposal during activation and inherited environment in a foreign
profile. Workspace migration tests verify the AI policy on new and existing workspaces.

A local VS Code 1.146.0 integration run installed the generated VSIX through the
real CLI alongside Kilo 7.8.30. Extension-host assertions verified effective AI
visibility configuration, sync exclusions, Kilo activation and the registered
sidebar-focus command; the real helper invoked that command successfully. This
isolated test used no user account, target GPU or model inference. Signed-in cloud
sync and final visual acceptance on the target machine remain separate checks.
The installer never edits the internal sync database or resolves cloud conflicts.
