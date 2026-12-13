"""Publish bgsiscript live modules (background systems that update without a hub reload).

    python tools/hot_release.py activeUsers           # publish hot_src/activeUsers.lua as the next version
    python tools/hot_release.py activeUsers --min-revision 86
    python tools/hot_release.py --embed               # copy every hot_src module into bgsiscript

Publishing writes hot/<name>/v<N>.lua (never overwritten, so the raw CDN can't serve a stale
copy) and bumps hot/manifest.json. Running hubs check the manifest every ~2 minutes and swap
the module in place. --min-revision is the oldest bgsiscript revision whose live-module ctx
the new version works with; it defaults to the previous value (or the current revision for a
new module). Run --embed before a full bgsiscript release so its built-in copy is current.
"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "hot_src"
OUT = ROOT / "hot"
MANIFEST = OUT / "manifest.json"
SCRIPT = ROOT / "bgsiscript"
HEADER = re.compile(r"^-- @hot (\w+) (\d+)\n")


def read(path):
    return path.read_text(encoding="utf-8").replace("\r\n", "\n")


def script_revision():
    match = re.search(r"Revision = (\d+), ScriptVersion", read(SCRIPT))
    return int(match.group(1))


def load_manifest():
    if MANIFEST.exists():
        return json.loads(read(MANIFEST))
    return {"schema": 1, "modules": {}}


def publish(name, min_revision):
    source_path = SRC / f"{name}.lua"
    source = read(source_path)
    header = HEADER.match(source)
    if not header or header.group(1) != name:
        sys.exit(f"{source_path} must start with '-- @hot {name} <version>'")
    manifest = load_manifest()
    previous = manifest["modules"].get(name, {})
    version = max(int(header.group(2)), int(previous.get("version", 0)) + 1)
    source = HEADER.sub(f"-- @hot {name} {version}\n", source, count=1)
    source_path.write_text(source, encoding="utf-8", newline="\n")
    target = OUT / name / f"v{version}.lua"
    if target.exists():
        sys.exit(f"{target} already exists")
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(source, encoding="utf-8", newline="\n")
    manifest["modules"][name] = {
        "version": version,
        "path": f"hot/{name}/v{version}.lua",
        "minRevision": min_revision or previous.get("minRevision") or script_revision(),
    }
    MANIFEST.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8", newline="\n")
    print(f"published {name} v{version} -> {target.relative_to(ROOT)}")


def embed():
    script = read(SCRIPT)
    for source_path in sorted(SRC.glob("*.lua")):
        source = read(source_path)
        header = HEADER.match(source)
        if not header:
            continue
        name, version = header.group(1), header.group(2)
        block = re.compile(rf"-- @hot-begin {name}\n.*?-- @hot-end {name}\n", re.S)
        replacement = (f"-- @hot-begin {name}\nHot.Builtin(\"{name}\", {version}, (function()\n"
                       f"{source}end)())\n-- @hot-end {name}\n")
        script, count = block.subn(lambda _: replacement, script)
        if count != 1:
            sys.exit(f"bgsiscript has {count} '-- @hot-begin {name}' blocks (expected 1)")
        print(f"embedded {name} v{version}")
    SCRIPT.write_text(script, encoding="utf-8", newline="\n")


if __name__ == "__main__":
    args = sys.argv[1:]
    if args == ["--embed"]:
        embed()
    elif args and not args[0].startswith("-"):
        minimum = None
        if "--min-revision" in args:
            minimum = int(args[args.index("--min-revision") + 1])
        publish(args[0], minimum)
    else:
        sys.exit(__doc__)
