"""Rebuild the self-contained PowerShell installer from Quellpaket."""

import argparse
import base64
import hashlib
import io
from pathlib import Path
import re
import textwrap
import uuid
import zipfile


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("version", help="Version recorded in Quellpaket/README.md")
    args = parser.parse_args()
    if not re.fullmatch(r"\d{4}\.\d{2}\.\d{2}\.\d+", args.version):
        parser.error("Expected a YYYY.MM.DD.N version")

    root = Path(__file__).resolve().parent
    source = root / "Quellpaket"
    installer = root / "Provision-LoKiEnte.ps1"
    readme = (source / "README.md").read_text(encoding="utf-8-sig")
    if not re.search(r"^Version: " + re.escape(args.version) + r"\s", readme, re.M):
        parser.error("Update the version in Quellpaket/README.md first")
    if not re.search(r"^Version: " + re.escape(args.version) + r"\s", (source / "README.de.md").read_text(encoding="utf-8-sig"), re.M):
        parser.error("Keep the English and German package versions aligned")
    paths = sorted(source.rglob("*"))
    files = {}
    for file in paths:
        # Reject name-surrogate tags such as junctions. Sync placeholders can
        # still be read and packed when the source lives in a synchronized folder.
        if file.is_symlink() or getattr(file.lstat(), "st_reparse_tag", 0) & 0x20000000:
            parser.error(f"Link in source package: {file}")
        if file.is_file():
            files[file.relative_to(source).as_posix()] = file.read_bytes()
    required = {
        "OperatingMode.ps1", "HybridManifest.ps1", "HybridRuntime.ps1", "Stop-LoKiEnte.ps1",
        "assets/lokiente.ico", "Setup.ps1", "Start-LocalAI.ps1", "Invoke-SetupRequest.ps1",
        "UpdatePolicy.ps1", "DependencyVersions.ps1", "Indexing.ps1", "VsCodeProfile.ps1", "vscode-startup/package.json", "vscode-startup/extension.cjs",
        "vscode-startup/sync-guide.cjs", "vscode-startup/security-view.cjs",
        "ToolchainAcceptance.ps1", "Test-Toolchain.ps1", "vscode-tests/toolchain.cjs",
        "ProvisionReport.ps1", "DesktopRunner.ps1", "desktop-runner/Launcher.cs", "vscode-startup/kilo-startup.cjs",
        "vscode-startup/diagnostics.cjs", "vscode-startup/toolchain-check.cjs",
        "vscode-startup/et-report.cjs", "vscode-startup/et-report.css", "vscode-startup/et-report.js", "vscode-startup/lokiente.png",
        "SecurityProfile.ps1", "Invoke-ETCheck.ps1", "security-probe/et.test.cjs", "security-probe/local-model.cjs", "security-probe/network-reference.cjs", "security-probe/gpu-sample.cjs", "security-probe/Measure-Gpu.ps1",
        "vscode-startup/extension.vsixmanifest", "vscode-startup/[Content_Types].xml",
        "WorkflowPolicy.ps1", "Invoke-ReviewedTask.ps1", "TaskPreparation.ps1",
        "WorkflowProgress.ps1", "KiloWorkflowTools.mjs", "WorkflowJob.mjs",
        "Run-ProjectCheck.mjs", "AcceptancePolicy.ps1", "AgentTemplates.ps1",
        "ApprovedWeb.cjs", "Read-ApprovedPage.cjs", "security-probe/approved-web.cjs", "vscode-startup/acceptance-configuration.cjs",
        "New-WelcomeTestProject.ps1", "welcome-example/package.json",
        "welcome-example/discount.cjs", "welcome-example/README.md", "welcome-example/README.de.md",
        "README.de.md", "WORKFLOW.md", "WORKFLOW.de.md", "VALIDATION.de.md",
        "templates/LOCAL-AI-RULES.md", "templates/LOCAL-AI-RULES.de.md",
        "templates/START_HERE.md", "templates/START_HERE.de.md",
        "templates/task.md", "templates/task.de.md",
    }
    if required - files.keys():
        parser.error(f"Missing source files: {sorted(required - files.keys())}")

    payload = io.BytesIO()
    with zipfile.ZipFile(payload, "w") as archive:
        for name, data in files.items():
            archive.writestr(zipfile.ZipInfo(name), data, zipfile.ZIP_DEFLATED, 9)
    with zipfile.ZipFile(payload, "r") as archive:
        if {name: archive.read(name) for name in archive.namelist()} != files:
            raise RuntimeError("Payload differs from the source package")
    data = payload.getvalue()
    digest = hashlib.sha256(data).hexdigest()
    encoded = "\n".join(textwrap.wrap(base64.b64encode(data).decode("ascii"), 120))
    script = installer.read_text(encoding="utf-8-sig")
    guard_source = files["OperatingMode.ps1"].decode("utf-8-sig").replace("\r\n", "\n")
    guard = "# BEGIN OPERATING MODE GUARD\n" + guard_source + "\n# END OPERATING MODE GUARD\n"
    if "# BEGIN OPERATING MODE GUARD" in script:
        script, count = re.subn(r"(?ms)^# BEGIN OPERATING MODE GUARD\n.*?^# END OPERATING MODE GUARD\n", lambda _: guard, script)
        if count != 1:
            raise RuntimeError("Installer must contain exactly one operating-mode guard")
    else:
        script = script.replace("$bundleVersion=", guard + "$bundleVersion=", 1)
    manifest_source = files["HybridManifest.ps1"].decode("utf-8-sig").replace("\r\n", "\n")
    manifest_guard = "# BEGIN HYBRID MANIFEST PREFLIGHT\n" + manifest_source + "\n# END HYBRID MANIFEST PREFLIGHT\n"
    if "# BEGIN HYBRID MANIFEST PREFLIGHT" in script:
        script, count = re.subn(r"(?ms)^# BEGIN HYBRID MANIFEST PREFLIGHT\n.*?^# END HYBRID MANIFEST PREFLIGHT\n", lambda _: manifest_guard, script)
        if count != 1:
            raise RuntimeError("Installer must contain exactly one hybrid manifest preflight")
    else:
        script = script.replace("$bundleVersion=", manifest_guard + "$bundleVersion=", 1)
    replacements = {
        r"(?m)^(\$bundleVersion=)'[^']+'": f"'{args.version}'",
        r"(?m)^(\$payloadSha256=)'[a-f0-9]{64}'": f"'{digest}'",
        r"(?ms)^(\$payloadBase64=)@'\n.*?\n'@": f"@'\n{encoded}\n'@",
    }
    for pattern, value in replacements.items():
        script, count = re.subn(pattern, lambda match: match[1] + value, script)
        if count != 1:
            raise RuntimeError("Installer must contain exactly one of each payload field")
    for role, name in (("Local", "Provision-LoKiEnte.ps1"),
                       ("HybridRemote", "Provision-LoKiEnte-HybridRemote.ps1"),
                       ("HybridClient", "Provision-LoKiEnte-HybridClient.ps1")):
        output = root / name
        variant, count = re.subn(r"(?m)^\$operatingMode='(?:Local|HybridRemote|HybridClient)'$", f"$operatingMode='{role}'", script)
        if count != 1:
            raise RuntimeError("Installer must declare exactly one fixed operating mode")
        temporary = output.with_name(f"{output.name}.{uuid.uuid4().hex}.tmp")
        try:
            output_bytes = variant.replace("\n", "\r\n").encode("utf-8-sig")
            temporary.write_bytes(output_bytes)
            temporary.replace(output)
        finally:
            temporary.unlink(missing_ok=True)
        (root / (name + ".sha256")).write_bytes((hashlib.sha256(output_bytes).hexdigest() + "  " + name + "\n").encode("ascii"))
    print(f"{args.version}: {len(files)} files, SHA-256 {digest}")


if __name__ == "__main__":
    main()
