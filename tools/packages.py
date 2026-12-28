"""Generate Setup's on-media menu and trusted compiler recipes from one catalog."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import subprocess

manifest = Path(__file__).resolve().parents[1] / "packages.json"


def require(condition, message):
    if not condition:
        raise SystemExit(f"{manifest}: {message}")


def pin(source, directory):
    """Refresh one archive after reviewing its paths and local Git commit."""
    def git(*args):
        return subprocess.check_output(["git", "-C", directory, *args])

    rev = git("rev-parse", "HEAD").decode().strip()
    digest = hashlib.sha256()
    for name in source["files"]:
        data = git("show", rev + ":" + name)
        digest.update(name.encode() + b"\0" + len(data).to_bytes(4, "little") + data)
    source.update(revision=rev, sha256=digest.hexdigest())


def generate(catalog, output):
    profile = catalog["media"].copy()
    require(profile.count("! Userland") == 1, "Userland must be required")
    # The image builder adds the group automatically for offline profiles too.
    profile.remove("! Userland")
    require(profile.count("! runit") == 1, "runit must be required")
    profile.remove("! runit")
    for tool in ("etc/ssl/certs/ca-certificates.crt", "bin/TCC.EXE", "usr/include/curses.h", "usr/lib64/libpdcurses.a"):
        require("! /" + tool in profile, f"rerunning Setup requires {tool}")
    rows = []
    for target, recipe in catalog["downloads"].items():
        require(re.fullmatch(r"[A-Z0-9_-]{1,51}\.EXE", target), target)
        directory = recipe.get("directory", "/bin")
        require(directory in ("/bin", "/usr/bin"), target)
        path = directory + "/" + target
        profile.append("@ " + path)
        if "binary" in recipe:
            binary = recipe["binary"]
            rev, digest = binary["revision"], binary["sha256"]
            require(path == "/bin/GCC.EXE" and binary["repo"] == "EFI64-DOS/gnu", target)
            require(re.fullmatch("[a-f0-9]{40}", rev) and re.fullmatch("[a-f0-9]{64}", digest), target)
            rows.append('    {"/bin/GCC.EXE", 0, 0, {NULL}, {{'
                        f'"EFI64-DOS/gnu", "{rev}", "{digest}", "CC1.EXE GCC.EXE "'
                        ' }}, 1},')
            continue
        freestanding = recipe.get("freestanding", False)
        require(type(freestanding) is bool and not (freestanding and recipe["curses"]), target)
        defines = recipe["defines"]
        require(len(defines) <= 4 and all(re.fullmatch(r"\w+(=\w+)?", d) for d in defines), target)
        options = ", ".join([json.dumps("-D" + d) for d in defines] + ["NULL"])
        require(type(recipe["curses"]) is bool, target)
        rows.append('    {"%s", %d, %d, {%s}, {' % (path, recipe["curses"], freestanding, options))
        require(1 <= len(recipe["sources"]) <= 2, target)
        files = set()
        for src in recipe["sources"]:
            repo, rev, digest = src["repo"], src["revision"], src["sha256"]
            require(re.fullmatch(r"[\w.-]+/[\w.-]+", repo, re.ASCII) and len(repo) <= 150, repo)
            require(re.fullmatch("[a-f0-9]{40}", rev) and re.fullmatch("[a-f0-9]{64}", digest), repo)
            paths = src["files"]
            require(paths, repo)
            for path in paths:
                name = Path(path).name
                require(re.fullmatch(r"([a-zA-Z0-9_.-]+/)*[a-zA-Z0-9_][a-zA-Z0-9_.-]*\.[ch]", path)
                        and ".." not in path.split("/") and len(path) < 100
                        and name not in files and name != "curses.h", path)
                files.add(name)
            rows.append('        {"%s", "%s", "%s",' % (repo, rev, digest))
            rows.append('         ' + json.dumps(" ".join(paths) + " ") + '},')
        require(len(files) <= 320 and any(f.endswith(".c") for f in files), target)
        rows.append("    }},")
    require(rows and len(profile) <= 36, "expected downloads and at most 36 menu entries")
    output.mkdir(exist_ok=True, parents=True)
    for name, lines in (("packages.inc", rows), ("NETWORK.LST", profile)):
        path = output / name
        text = "\n".join(lines) + "\n"
        if not path.exists() or path.read_text() != text:
            path.write_text(text)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument("--output", type=Path)
    action.add_argument("--pin", nargs=3, metavar=("TARGET", "SOURCE_INDEX", "CHECKOUT"))
    args = parser.parse_args()
    data = json.loads(manifest.read_text())
    if args.pin:
        target, index, folder = args.pin
        recipe = data["downloads"][target]
        if "binary" in recipe:
            require(target == "GCC.EXE" and index == "0", target)
            source = dict(recipe["binary"], files=["CC1.EXE", "GCC.EXE"])
            pin(source, folder)
            del source["files"]
            recipe["binary"] = source
        else:
            pin(recipe["sources"][int(index)], folder)
        manifest.write_text(json.dumps(data, indent=2) + "\n")
    else:
        generate(data, args.output)
