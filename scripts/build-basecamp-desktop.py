#!/usr/bin/env python3
"""Build and verify the three native Basecamp LGXs and their per-platform installer."""
import argparse
import hashlib
import json
import platform
import shutil
import subprocess
import tarfile
from pathlib import Path
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parent.parent
MODULES = {
    "palace_vm": ("palace-vm-lgx-portable", "logos-palace_vm-module-lib.lgx"),
    "palace_core": ("palace-core-lgx-portable", "logos-palace_core-module-lib.lgx"),
    "logos_palace_ui": ("logos-palace-ui-lgx-portable", "logos-logos_palace_ui-module.lgx"),
}
PLATFORMS = {
    ("Linux", "x86_64"): ("x86_64-linux", "linux-amd64", ".so"),
    ("Darwin", "arm64"): ("aarch64-darwin", "darwin-arm64", ".dylib"),
}


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(archive, name, variant, suffix):
    metadata = json.loads((ROOT / "packages" / name / "metadata.json").read_text())
    with tarfile.open(archive, "r:gz") as lgx:
        manifest = json.load(lgx.extractfile("manifest.json"))
        plugin = name + "_plugin" + suffix
        if (manifest["name"] != name or manifest["version"] != metadata["version"]
                or manifest["main"].get(variant) != plugin):
            raise ValueError(f"Incorrect LGX target or identity in {archive.name}")
        prefix = f"variants/{variant}/"
        header = lgx.extractfile(prefix + plugin).read(20)
        if variant == "linux-amd64":
            matches = header.startswith(b"\x7fELF\x02\x01") and header[18:20] == b"\x3e\x00"
        else:
            matches = header.startswith(b"\xcf\xfa\xed\xfe\x0c\x00\x00\x01")
        if not matches:
            raise ValueError(f"Unexpected native architecture in {archive.name}")
        if name == "logos_palace_ui":
            src = ROOT / "packages" / name / "src"
            for qml in (src / "qml").rglob("*.qml"):
                if lgx.extractfile(prefix + qml.relative_to(src).as_posix()).read() != qml.read_bytes():
                    raise ValueError(f"Outdated QML in {archive.name}: {qml.name}")


def build():
    outputs = subprocess.check_output([
        "nix", "build", "--no-link", "--print-out-paths", "--no-write-lock-file",
        *[".#" + attr for attr, _ in MODULES.values()],
    ], cwd=ROOT, text=True)
    return [Path(line) for line in outputs.splitlines()]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=ROOT / ".artifacts" / "desktop")
    parser.add_argument("--lgx-dir", type=Path, help="Repackage already-built native LGXs")
    args = parser.parse_args()
    target = PLATFORMS.get((platform.system(), platform.machine()))
    if not target:
        parser.error("Select a native Linux x86_64 or macOS arm64 runner")
    system, variant, suffix = target
    inputs = [args.lgx_dir] if args.lgx_dir else build()
    args.output.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory() as tmp:
        bundle = Path(tmp) / ("logos-palace-" + system)
        lgx_dir = bundle / "lgx"
        lgx_dir.mkdir(parents=True)
        sums = []
        for name, (_, filename) in MODULES.items():
            candidates = [d / filename for d in inputs if (d / filename).is_file()]
            if len(candidates) != 1 or candidates[0].is_symlink():
                raise ValueError(f"Expected exactly one regular {filename}")
            path = lgx_dir / filename
            shutil.copyfile(candidates[0], path)
            verify(path, name, variant, suffix)
            sums.append(f"{sha256(path)}  {filename}\n")
        (lgx_dir / "SHA256SUMS").write_text("".join(sums))
        for docs in ("LICENSE", "SECURITY.md"):
            shutil.copyfile(ROOT / docs, bundle / docs)
        scripts = ROOT / "scripts"
        if system == "x86_64-linux":
            shutil.copyfile(scripts / "install-palace-linux.sh", bundle / "install-palace-linux.sh")
            instructions = (scripts / "INSTALAR.md").read_text().replace(
                "palace-linux-x86_64.tar.gz", bundle.name + ".tar.gz").replace(
                "cd palace-linux\n", "cd " + bundle.name + "\n")
        else:
            installer = bundle / "Instalar.command"
            shutil.copyfile(scripts / "build-basecamp-macos.command", installer)
            installer.chmod(0o755)
            instructions = (scripts / "build-basecamp-macos.md").read_text()
        (bundle / "INSTALAR.md").write_text(instructions)
        result = args.output / (bundle.name + ".tar.gz")
        with tarfile.open(result, "w:gz") as tar:
            tar.add(bundle, arcname=bundle.name)
        (args.output / (result.name + ".sha256")).write_text(f"{sha256(result)}  {result.name}\n")
        print(result)


if __name__ == "__main__":
    main()
