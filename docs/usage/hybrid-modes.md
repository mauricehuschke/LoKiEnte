# Local and hybrid operating modes

[Deutsch](hybrid-modes.de.md) · [Usage reference](README.md)

This branch builds three standalone installers from the same source package.
The hybrid variants require acceptance on both Windows machines before release.
[Run the ordered target tests](hybrid-tests.md) after copying the current installers.

| Installer | Role | Default installation directory |
| --- | --- | --- |
| `Provision-LoKiEnte.ps1` | Local development and inference | Current PowerShell working directory |
| `Provision-LoKiEnte-HybridRemote.ps1` | GPU machine providing models over LM Link | Current PowerShell working directory |
| `Provision-LoKiEnte-HybridClient.ps1` | Development machine using the bound remote GPU | Current PowerShell working directory |

Open PowerShell in the desired installation directory before each command. The
examples explicitly use `-InstallRoot (Get-Location).Path`. This also applies when
the installer is stored elsewhere; use its full path after `-File` in that case.
Use a separate directory for each role. The lifecycle paths below assume example
roots `D:\LoKi-HybridRemote` and `D:\LoKi-HybridClient`; adjust them to your folders.

All roles install the same Git, Node, curl, ripgrep, VS Code, Kilo and LM Studio
toolchain. Each installation has its own identity, managed profile, projects,
runtime state, backups, reports and desktop shortcut. Base programs and the
LM Studio model directory retain their standard locations. Existing installations
remain Local. An installation directory cannot be converted to a different role.

**Only one installation may run on a PC at a time.** Local and HybridRemote can
coexist in different directories on the GPU PC. A HybridRemote host and its client
run on different PCs. Provisioning, launch, acceptance and model-controller entry
points coordinate through a machine-wide reservation before model/tool changes.
Live process identities include creation time, so PID reuse does not preserve an
old reservation. Concurrent starts are serialized. PowerShell operations are tracked
by their reservations. If Windows omits the command line for a potential router,
VS Code process or LoKiEnte editor collector, the guard checks that PID again.
If the candidate has exited, the check continues. If it is still unreadable, the
message identifies its executable, PID and session. A failed process query or
inaccessible or corrupt coordination state also blocks a start. Nothing is killed
to make room. LM Link may stay enabled for Local model startup and Configure:
local loads remain `--exact --local`, and instances hosted on other connected
LM Link peers are ignored. Device-tagged instances that cannot be attributed to
such a peer still block model work. A Link that is still connecting or
disconnecting blocks until it is online or offline.

## Installation path 1: Local — one PC

Local is the alternative to the two-machine hybrid setup. From its installation
directory run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IndexingMode Off -RunAcceptanceTest
```

**Hybrid order: provision/start Remote, transfer its manifest, then provision Client.**
For normal use start host before client; stop client before host.

## Installation path 2: HybridRemote — prepare and start the GPU host first

LM Link may stay enabled while provisioning and running the local host acceptance;
host model loads stay `--local`, and instances on other peers are ignored:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridRemote.ps1 -InstallRoot (Get-Location).Path -ModelMode Dual -ModelAction Configure -IndexingMode Off -UseRecommendedModelsBasedOnGPU -SilentMode -RunAcceptanceTest
```

Complete LM Studio first-run setup and LM Link account/device pairing yourself.
Provisioning retains the existing hardware, exact-file, model inference, tool-call
and real Kilo acceptance checks. A skipped or blocked check remains unverified.
Close the managed acceptance window. Start **LoKiEnte HybridRemote** or:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Start-LocalAI.ps1
```

The host stops its own idle router and unloads only its verified idle instances,
then enables LM Link and exports `D:\LoKi-HybridRemote\hybrid-host.json` with the
device identifier and verified model roles. It does not open an editor/project
picker. The host reservation remains active until an explicit successful stop,
including when a connection attempt needs manual login or access repair.
Starting an already active host again preserves connected clients and their models.

## Installation path 3: HybridClient — only after the host is ready

Keep the Remote host running. Install/initialize LM Studio on the development
machine and complete account/device pairing. Transfer the exported `hybrid-host.json`
and place it **beside `Provision-LoKiEnte-HybridClient.ps1`**. The installer reads
the device identifier automatically; opening the JSON is unnecessary. LM Link
does not transfer this file or your projects. Run:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IndexingMode Off -SilentMode -RunAcceptanceTest
```

For a file elsewhere, add `-RemoteManifestPath 'C:\Transfers\hybrid-host.json'`.
An explicit path wins over the adjacent file, which wins over a saved path.
Relative explicit paths use the current PowerShell directory. Missing/invalid
selected files stop without falling back to another file. Saved device bindings
remain checked. An intentional device change also requires
`-RemoteDeviceIdentifier` with the new identifier.


The client uses the manifest's already verified host model choices. It does not
require a local NVIDIA GPU, download local coding models or calculate model
recommendations from client RAM/VRAM. Do not pass local GPU recommendation/offload
switches. Hybrid roles require Dual. HybridClient supports Off, OnDemand and
Automatic indexing: only the verified embedding runs locally on the CPU, with
client RAM checks and the same embedding/LanceDB acceptance as Local.
Configure and normal startup activate the already paired Link automatically;
missing sign-in/access and connection deadlines produce explicit errors.
Keep reuses saved model/indexing configuration without model/Link activation or
downloads; an explicitly requested live acceptance starts the runtime separately.
`-AuditOnly` inspects the client's local tools and marks local GPU/model checks
not applicable. It leaves remote device/model/inference evidence unverified.

The API and router remain on client loopback (`127.0.0.1:1234/1235` by default).
LM Link carries inference to the bound device. No public listening port is opened.
The client verifies its own chat, tool call and tool-result round trip for each
remote role, then uses the same actual managed VS Code/Kilo acceptance as Local.
Ordinary startup retains project selection, Git cloning/repair and the console-free
desktop launcher. It enables the already configured LM Link before connecting.

**No local fallback.** Each request checks the bound peer and the exact remote
model/variant, then verifies the loaded instance's device, context and parallelism.
The router independently checks the device returned by the controller. Offline
peers, missing files, changed variants, busy or foreign instances reject the request.
Because the current `lms load --exact` selects the first matching file path across
devices, an identical path on multiple devices is rejected before loading. Remove
that ambiguity explicitly; the preferred-device setting alone cannot resolve it
safely for this CLI path.

## Updates and the manifest

Keep `hybrid-host.json` beside the client installer when replacing the installer
and checksum. Configure validates it again and saves the resolved path/device;
Keep reuses verified saved model configuration without reading a new manifest.
After host model changes, stop client then host, configure/start Remote first,
transfer its new manifest and configure Client afterwards.

## Stop before changing modes

Close the active installation's managed VS Code windows and finish its model work.
The stop script requires PowerShell 7.4 or newer: run it with `pwsh`, not
`powershell.exe` (Windows PowerShell 5.1).

```powershell
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Stop-LoKiEnte.ps1
# On the GPU PC, after clients have stopped:
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Stop-LoKiEnte.ps1
```

Use the same command with the Local installation path when leaving Local mode.
Stop refuses running managed editor windows and foreign/busy/unverified model
instances. Instances hosted on another connected LM Link peer are not this PC's
models; stop neither unloads them nor treats them as a conflict. It uses guarded
router shutdown and targeted owned-model unloads. LM Link stays in its current
state because other LM Studio uses may rely on it; add `-DisableLmLink` to disable
it as part of a hybrid stop. An active client must stop before its host. Then
launch the other installation normally. Closing a console alone is insufficient
while a router or host Link reservation remains active. After a crash, dead process
reservations are discarded; surviving routers/editors and an active host reservation
still block another mode. Inspect corrupt coordination state rather than deleting it.
HybridClient also reserves its Link activation before enabling it, so a crash
during startup cannot silently free the PC for another mode. Use its stop command.

`provisioning-report.json` records the operating mode and model/device evidence.
Reports, `installation-mode.json`, `hybrid-host.json` and runtime data remain local;
inspect them before sharing. This implementation uses no Docker or Hyper-V.

Manufacturer references: [LM Link APIs](https://lmstudio.ai/docs/developer/core/lmlink),
[CLI Link status](https://lmstudio.ai/docs/cli/link/link-status),
[CLI load implementation](https://github.com/lmstudio-ai/lms/blob/7793014a3dc27ca2716c9ebc763b22e278c3bc1b/src/subcommands/load.ts).
