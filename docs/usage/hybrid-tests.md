# Test order: Local, HybridRemote and HybridClient

[Deutsch](hybrid-tests.de.md) · [Setup](hybrid-modes.md)

Test the GPU machine independently before testing both machines together. Example
GPU roots: `D:\LoKi` and `D:\LoKi-HybridRemote`; development root: `D:\LoKi-HybridClient`.
Reuse existing installations and retained model files; do not delete user data.
Use installers/checksums from the same `2026.11.30.5` build. No Docker/Hyper-V is needed.

| Step | Machine / action | Expected result |
| --- | --- | --- |
| 01 | Both: verify installer SHA-256 files and close managed windows. | Checksums match; LM Link on the GPU PC is either offline or online (not connecting/disconnecting) before Local/host provisioning. |
| 02 | GPU: provision Local Configure with full acceptance, then start its shortcut. | All model roles and real tool/Kilo round trips pass, including visible completion; project selection works. |
| 03 | GPU: close Local windows and run its explicit stop command. | Owned router/models stop; project/model files remain. |
| 04 | GPU: provision HybridRemote separately with Configure and full acceptance. | Same tools/model acceptance pass; Local profiles/projects survive. Close the acceptance window. |
| 05 | GPU: start HybridRemote, complete Link account pairing if needed, then start it again. | A device-bound verified `hybrid-host.json` is exported; repeated start preserves the active host. |
| 06 | GPU: start Local while HybridRemote remains active. | Clear refusal before models/editor start; host continues. |
| 07 | Client: transfer host manifest, pair devices, provision HybridClient Configure with full acceptance. | No local NVIDIA requirement; every coding/review role executes on the bound host and passes real Kilo acceptance. |
| 08 | Client: normal launch, model changes, project selection/clone/repair and a small inspectable task. GPU: start HybridRemote again during client use. | Projects/tools remain on the client; coding inference stays remote; host restart does not interrupt clients. |
| 09 | GPU: try to stop the host with client instances active. Then close/stop client, stop host and start Local. | Host initially preserves foreign/client instances. Ordered client-before-host stop permits Local. |
| 10 | GPU: start HybridRemote while Local is active. Then stop both and start both shortcuts nearly simultaneously. | Exclusion works in both directions; exactly one active reservation wins the race; no running instance is displaced. |
| 11 | Restore host/client operation, interrupt the test host connection and issue a client request. Restore connection and restart client cleanly. | Bounded actionable error, no local coding fallback; real inference resumes after recovery. |
| 12 | Stop client; use manifest copies with wrong device, missing model and invalid context/output limits. Test foreign instances/ambiguous model copies. | Refusal without changing foreign models or the original manifest. Restore the original manifest. |
| 13 | Stopped client: Keep with SkipAcceptanceTest, then Configure/full acceptance. Reprovision host after stopping clients/host. | Keep performs no model/Link activation or new inference claims; Configure activates client Link itself; settings/projects/weights survive. |
| 14 | Client: OnDemand without/with `-StartIndexing`, then Automatic with full acceptance. | Only CPU embeddings run locally; real embedding/LanceDB write/search checks pass with RAM reserve retained. |
| 15 | Test project only, no active task: abruptly terminate one explicitly identified managed test process and restart, then stop normally. | Dead PID reservations expire; surviving routers/editors and active hybrid Link remain protected; no foreign process is killed. |

A negative case is verified when the expected safe refusal was observed. Its
failed installation report remains INCOMPLETE/FAIL/BLOCKED; it is not converted
to a successful provisioning. Save unexpected failure evidence and repair that
step before treating later positive steps as passed.

## Initial positive provisioning commands

Before each provisioning command, open PowerShell in the desired installation
directory for that role on the corresponding machine and place its installer there.
The commands explicitly target the current directory. The lifecycle commands use
the example roots above; adjust those paths to your chosen folders. SilentMode confirms
installation startup. Workspace Trust, account pairing and the actual visible Kilo
response still require your decision/observation; missing evidence is not a pass.

GPU, step 02:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IncludeFastModel -AllowPartialGpuOffload -IndexingMode Off -UpdatePolicy lts -UseRecommendedModelsBasedOnGPU -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Step 03:

```powershell
pwsh -NoProfile -File D:\LoKi\app\Stop-LoKiEnte.ps1
```

GPU, step 04:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridRemote.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -ModelMode Dual -IncludeFastModel -AllowPartialGpuOffload -IndexingMode Off -UpdatePolicy lts -UseRecommendedModelsBasedOnGPU -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Step 05 after closing acceptance:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Start-LocalAI.ps1
```

Keep the host running. Transfer `D:\LoKi-HybridRemote\hybrid-host.json` beside
`Provision-LoKiEnte-HybridClient.ps1` on the client. Client, step 07:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Configure -IndexingMode Off -UpdatePolicy lts -SilentMode -WorkspaceTrust -RunAcceptanceTest
```

Also test Client Configure with an external `-RemoteManifestPath 'C:\Transfers\hybrid-host.json'`
without an explicit device identifier: explicit path before adjacent file, adjacent
file before an old saved path, saved-path reuse without an adjacent file. Invalid
selected files or a different saved device must stop before model changes.

Ordered stop/switch, step 09:

```powershell
# Client first, after closing managed windows:
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Stop-LoKiEnte.ps1
# Then on the GPU machine:
pwsh -NoProfile -File D:\LoKi-HybridRemote\app\Stop-LoKiEnte.ps1
pwsh -NoProfile -File D:\LoKi\app\Start-LocalAI.ps1
```

Step 13 on the stopped client, initially without fresh runtime acceptance:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\Provision-LoKiEnte-HybridClient.ps1 -InstallRoot (Get-Location).Path -ModelAction Keep -IndexingMode Off -UpdatePolicy lts -SilentMode -SkipAcceptanceTest
```

Then repeat step 07. For step 14 use the same Configure command with
`-IndexingMode OnDemand`, then `-IndexingMode Automatic`. Start OnDemand indexing:

```powershell
pwsh -NoProfile -File D:\LoKi-HybridClient\app\Start-LocalAI.ps1 -StartIndexing
```

Grant Kilo's one-time project indexing consent and wait for indexing to complete.
Automatic does not grant that consent on your behalf.

Close managed windows before reprovisioning. LM Link may remain enabled when
returning to Local; instances on other peers are ignored. A device-tagged instance
that is not on a listed peer, or a foreign local instance, is not silently stopped.

## Evidence per step

| Evidence | Purpose |
| --- | --- |
| `provisioning-report.json` at each root | Current build, operating role, parameters, environment, errors and model checks; verify run time. |
| `diagnostics/toolchain/latest.json`, `latest.junit.xml` | Actual complete acceptance. Only PASS including required visible response counts; never reuse an old run's PASS. |
| `runtime/link-logs`, `runtime/model-pool.json`, `runtime/router-events.jsonl` | Device binding, owned instances, exact models/variants and observed remote requests. |
| GPU machine LM Studio model/GPU display during client requests | Confirms execution on the intended GPU machine. Hardware inventory alone does not prove GPU inference. |
| `runtime/embedding-status.json` and embedding/LanceDB cases | Local CPU embeddings and actual indexing write/search when enabled. |
| `workspaces.json`, custom settings and test project | Profile separation and preserved data after update/switch. |

Copy reports locally under a test-run name before another provisioning overwrites
latest files. They may contain local paths/project information. Keep blocked,
missing and failed cases visible. PR/release publication follows successful target acceptance.
