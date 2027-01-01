"""Stage pinned native tool packages for Setup from the Rust developer prefix."""
import argparse
import json
import re
import shutil
import subprocess
from pathlib import Path
from packages import manifest, pin

root = manifest.parents[1]
triple = "x86_64-unknown-efi64dos"
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("stage", type=Path)
parser.add_argument("output", type=Path, help="new directory for package Git repositories")
parser.add_argument("--work", type=Path, default=Path("build/native"))
parser.add_argument("--only", choices=("git", "rustc", "cargo"), help="Stage one package")
args = parser.parse_args()
args.output.mkdir(parents=True)
catalog = json.loads(manifest.read_text())


def commit(repo):
    return subprocess.check_output(["git", "-C", repo, "rev-parse", "HEAD"], text=True).strip()


def notices(name):
    # Collect upstream license texts for the actual target dependency closure.
    project = args.work / "upstream/cargo"
    cmd = ["cargo", "efi64dos", "tree", "--offline", "--prefix", "none", "-e", "normal",
           "--format", "{p} {l}", "-p", name if name == "cargo" else "rustc-main"]
    if name == "rustc":
        project = root / "cmake-build-debug/rust/compiler-sources" / commit_id
        cmd += ["--features", "llvm"]
    tree = subprocess.check_output(cmd, cwd=project, text=True)
    registry = Path.home() / ".cargo/registry/src"
    result = bytearray()
    seen = set()
    for row in sorted(set(tree.splitlines())):
        package, version, *_ = row.split()
        key = package + "-" + version[1:]
        if key in seen:
            continue
        seen.add(key)
        folder = next(registry.glob("*/" + key), None)
        if not folder:
            continue
        url = f"https://crates.io/api/v1/crates/{package}/{version[1:]}/download"
        result.extend(f"\n{key}   Source: {url}\n".encode())
        for f in sorted(folder.iterdir()):
            if f.is_file() and f.name.upper().startswith(("LICENSE","COPYING","NOTICE","COPYRIGHT")):
                result.extend(f.read_bytes() + b"\n")
    return result


commit_id = re.search(r'REVISION\s*=\s*["\']([a-f0-9]{40})', (root/"rust/toolchain.py").read_text())[1]
sysroot = args.stage / "usr/lib/rustlib" / triple
if args.only in (None, "rustc", "cargo") and not (sysroot/"lib").is_dir():
    raise SystemExit("Missing Rust sysroot")
libs = sorted(str(f.relative_to(args.stage)) for f in sysroot.rglob("*") if f.is_file()) if args.only in (None, "rustc") else []
common = (root/"system/LICENSE.MIT").read_bytes() + (root/"musl-libc/upstream/COPYRIGHT").read_bytes()
for tool, repo, files in [
    ("git","git",["usr/share/GIT-LICENSE.txt","usr/bin/git-remote-http.exe","usr/bin/git-remote-https.exe","usr/bin/git.exe"]),
    ("rustc","rust",["usr/share/RUST-LICENSE.txt", *libs, "usr/bin/efi64dos-rust-link.exe","usr/bin/rustc.exe"]),
    ("cargo","rust",["usr/share/CARGO-LICENSE.txt","usr/bin/cargo.exe"]),
]:
    if args.only and tool != args.only:
        continue
    folder = args.output / tool
    folder.mkdir()
    source = {"repo":"EFI64-DOS/"+repo, "files":[]}
    for index, path in enumerate(files):
        # Keep tar members short even with GitHub's repository + SHA prefix.
        alias = f"f{index:02d}"
        source["files"].append(alias)
        src = args.stage / path
        if not index:
            if tool == "cargo":
                src = args.stage / "usr/share/RUST-LICENSE.txt"
            data = src.read_bytes() + common
            if tool != "git":
                data += notices(tool)
            else:
                data += ("\nCorresponding source: https://github.com/EFI64-DOS/git/tree/"
                         + commit(root/"git") + "\n").encode()
            (folder/alias).write_bytes(data)
        else:
            assert src.stat().st_size < 100*1024*1024
            shutil.copyfile(src,folder/alias)
    (folder/"FILES.txt").write_text("".join(f"{k} /{v}\n" for k,v in zip(source["files"],files)))
    repos = [repo,"musl-libc","rust","llvm","gnu","zlib"]
    (folder/"SOURCES.txt").write_text("".join(f"https://github.com/EFI64-DOS/{n}/tree/{commit(root/n)}\n" for n in sorted(set(repos))))
    for cmd in (["init","-q","-b","packages/"+tool],["add","."],["commit","-qm","Package native "+tool+" for Setup"]):
        subprocess.run(["git","-C",folder,*cmd],check=True)
    pin(source,folder)
    source["files"]=["/"+f for f in files]
    catalog["downloads"][tool+".exe"]={"directory":"/usr/bin","binary":source}
    print(tool,source["revision"],len(files),flush=True)
manifest.write_text(json.dumps(catalog,indent=2)+"\n")
