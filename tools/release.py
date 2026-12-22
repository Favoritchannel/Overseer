"""Checks the addon (syntax, tests, forbidden calls, leaks, fonts, file list), then builds the zip.
Needs lua5.1 and luac5.1, on the PATH or in the folder given with --lua.

  python -I tools/release.py                      check and build release/Overseer-<version>.zip
  python -I tools/release.py --install <AddOns>   also put the addon into that folder
"""
import pathlib
import re
import shutil
import subprocess
import sys
import zipfile
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parent.parent
FOLDER = "!Overseer"
ADDON = ROOT / FOLDER
LUA = sys.argv[sys.argv.index("--lua") + 1] if "--lua" in sys.argv else None
SHIPPED = {".lua", ".toc", ".xml", ".png", ".ttf", ".txt"}
TEXT = {".lua", ".toc", ".xml", ".md", ".txt", ".py", ".sh"}
POLISH = set("ąćęłńóśźżĄĆĘŁŃÓŚŹŻ")

# The addon only looks and changes the player's own settings; it never plays, writes or invites.
FORBIDDEN = ["SendChatMessage", "SendAddonMessage", "C_ChatInfo", "RunScript", "loadstring", "RunMacroText", "RunMacro",
             "CastSpell\\w*", "UseAction", "TargetUnit", "InviteUnit", "C_PartyInfo", "AcceptTrade", "UseContainerItem",
             "PickupContainerItem", "setfenv", "getfenv", "seterrorhandler", "SetBinding", "ConsoleExec"]
# A global of the client that the journal listens to when it is there.
ALLOWED = {("Journal.lua", "BugGrabber")}
# The one key the player sets on the Settings page, and the version number for other copies of the addon.
ALLOWED_CALLS = {("SettingsPage.lua", "SetBinding"), ("Version.lua", "C_ChatInfo"), ("Version.lua", "SendAddonMessage")}
LEAKS = [(r"\b[A-Za-z]:[\\/]\w", "machine path"),
         (r"\b(TODO|FIXME|XXX|HACK)\b", "unfinished note")]
# Names that must not get out, one "reason<tab>pattern" a line. The list itself stays on the author's computer.
PRIVATE = ROOT / ".private" / "leaks.txt"
for row in PRIVATE.read_text(encoding="utf-8").splitlines() if PRIVATE.exists() else []:
    if row.strip() and not row.startswith("#"):
        why, pattern = row.split("\t", 1)
        LEAKS.append((pattern, why))


def tool(name):
    found = shutil.which(name, path=LUA)
    return found or sys.exit(f"{name} not found: put it on the PATH or give its folder with --lua")


def run(*command):
    r = subprocess.run(command, cwd=ROOT, capture_output=True, text=True, encoding="utf-8", errors="replace")
    return r.returncode, (r.stdout + r.stderr).strip()


def where(path, text, at):
    return f"{path.relative_to(ROOT).as_posix()}:{text.count(chr(10), 0, at) + 1}"


def check():
    bad = []
    for p in ADDON.rglob("*"):
        if p.is_file() and p.suffix not in SHIPPED:
            bad.append(f"{p.name}: this kind of file does not belong in the addon")
    for p in sorted(ADDON.rglob("*.lua")):
        code, out = run(tool("luac5.1"), "-p", str(p))
        if code:
            bad.append(f"syntax: {out}")
        text = p.read_text(encoding="utf-8")
        for name in FORBIDDEN:
            for m in re.finditer(rf"\b{name}\b", text):
                if (p.name, m.group(0)) not in ALLOWED_CALLS:
                    bad.append(f"{where(p, text, m.start())}: forbidden call {m.group(0)}")
        for m in re.finditer(r"[^\x00-\x7f]", text):
            ch = m.group(0)
            fits = 0x400 <= ord(ch) <= 0x45F or ch in "ґҐ" or (p.stem in ("plPL", "Core") and ch in POLISH)
            if not fits:
                try:
                    ch.encode("cp1252")
                except UnicodeEncodeError:
                    bad.append(f"{where(p, text, m.start())}: the game font has no {ch!r}")
    for p in ROOT.rglob("*"):
        if p.is_file() and p.suffix in TEXT and not {"release", ".private"} & set(p.relative_to(ROOT).parts) and p != pathlib.Path(__file__).resolve():
            text = p.read_text(encoding="utf-8")
            for pattern, why in LEAKS:
                for m in re.finditer(pattern, text):
                    if (p.name, m.group(0)) in ALLOWED:
                        continue
                    bad.append(f"{where(p, text, m.start())}: {why}: {m.group(0)!r}")
    toc = (ADDON / f"{FOLDER}.toc").read_text(encoding="utf-8")
    listed = {l.strip().replace("\\", "/") for l in toc.splitlines() if l.strip() and not l.startswith("#")}
    there = {p.relative_to(ADDON).as_posix() for p in ADDON.rglob("*.lua")}
    bad += [f"listed but missing: {f}" for f in listed - there] + [f"not in the list: {f}" for f in there - listed]
    code = "".join(p.read_text(encoding="utf-8") for p in ADDON.rglob("*.lua"))
    kit = (ADDON / "UI" / "Kit.lua").read_text(encoding="utf-8")
    for p in (ADDON / "Art").glob("*.png"):
        name = p.stem.split("_", 1)[-1]
        if f'"{p.stem}"' not in code and f'"{name}"' not in code and f"{p.stem} =" not in kit:
            bad.append(f"picture never used: {p.name}")
    groups = re.search(r"for _, name in ipairs\(\{ (.*?) \}\) do\n\t\tlocal command", (ROOT / "tests/overseer_test.lua").read_text(encoding="utf-8")).group(1)
    names = re.findall(r'"(\w+)"', groups)
    # The screens of nine languages in up to six fonts take the longest, so each language is a job of its own.
    names = [(n,) for n in names if n != "screens"] + [("screens", p.stem[:2]) for p in (ADDON / "Locales").glob("*.lua")]
    with ThreadPoolExecutor(6) as pool:
        results = list(pool.map(lambda g: (" ".join(g), *run(tool("lua5.1"), "tests/overseer_test.lua", *g)), names))
    passed = 0
    for name, code, out in results:
        m = re.search(r"(\d+) passed, 0 failed", out)
        if code or not m:
            bad.append(f"tests {name}: {out[-900:]}")
        else:
            passed += int(m.group(1))
    print(f"{passed} checks in {len(names)} runs passed")
    return bad


def build():
    version = re.search(r"^## Version: (\S+)", (ADDON / f"{FOLDER}.toc").read_text(encoding="utf-8"), re.M).group(1)
    out = ROOT / "release" / f"Overseer-{version}.zip"
    out.parent.mkdir(exist_ok=True)
    with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
        for p in sorted(ADDON.rglob("*")):
            if p.is_file():
                # A fixed date: the same files always give the same archive.
                entry = zipfile.ZipInfo((pathlib.Path(FOLDER) / p.relative_to(ADDON)).as_posix(), (2026, 1, 1, 0, 0, 0))
                entry.compress_type = zipfile.ZIP_DEFLATED
                z.writestr(entry, p.read_bytes())
    return out


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    problems = check()
    if problems:
        print("\n".join(problems))
        sys.exit("release check FAILED")
    print("release check clean")
    made = build()
    print("built", made.relative_to(ROOT), made.stat().st_size, "bytes")
    if "--install" in sys.argv:
        target = pathlib.Path(sys.argv[sys.argv.index("--install") + 1]) / FOLDER
        if target.exists():
            shutil.rmtree(target)
        shutil.copytree(ADDON, target)
        print("installed")
