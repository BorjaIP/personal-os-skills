#!/usr/bin/env python3
"""Detect the agent harnesses on this machine and check what they carry.

    python3 scripts/harness_install.py detect    # what is here
    python3 scripts/harness_install.py targets   # machine-readable dest<TAB>harnesses
    python3 scripts/harness_install.py plan      # what install.sh would change
    python3 scripts/harness_install.py diff      # drift and orphans, exit 1 if any
    python3 scripts/harness_install.py prune     # remove this repo's copies that are no longer selected

install.sh does the copying, so this file stays read-only except for `prune`.
A skill counts as "ours" only when its installed copy carries the
`.personal-os-skill` marker, which is what makes prune safe: it never removes a
skill the repo did not put there.
"""
import argparse
import hashlib
import json
import os
import pathlib
import re
import shutil
import sys

REPO = pathlib.Path(__file__).resolve().parent.parent
SKILLS = REPO / "skills"
REGISTRY = REPO / "harnesses.json"
CONFIG = pathlib.Path(os.environ.get("XDG_CONFIG_HOME", pathlib.Path.home() / ".config")) / "personal-os-skills"
MARKER = ".personal-os-skill"
ENABLE, SKIP, ONLY = set(), set(), set()


def expand(p):
    return pathlib.Path(os.path.expanduser(p))


def registry():
    return json.loads(REGISTRY.read_text())


def skill_family(path):
    m = re.search(r"^\s+family:\s*[\"']?([\w-]+)", (path / "SKILL.md").read_text(errors="ignore"), re.M)
    return m.group(1) if m else "other"


def selection():
    """The per-machine profile install.sh saves in skills.env."""
    env = CONFIG / "skills.env"
    skip, skip_fam = set(), set()
    if env.exists():
        for line in env.read_text().splitlines():
            key, _, value = line.partition("=")
            value = value.strip().strip('"')
            if key == "SKILL_SKIP":
                skip = {x for x in value.split(",") if x}
            elif key == "SKILL_SKIP_FAMILIES":
                skip_fam = {x for x in value.split(",") if x}
    return skip, skip_fam


def has_placeholders(path):
    return any("{{" in f.read_text(errors="ignore") for f in path.rglob("*") if f.is_file())


def skill_hash(path):
    h = hashlib.sha256()
    for f in sorted(p for p in path.rglob("*") if p.is_file() and p.name != MARKER):
        h.update(str(f.relative_to(path)).encode())
        h.update(f.read_bytes())
    return h.hexdigest()[:16]


def repo_skills():
    """name -> hash, or None for skills install.sh renders per machine."""
    skip, skip_fam = selection()
    out = {}
    if not SKILLS.is_dir():
        return out
    for d in sorted(SKILLS.iterdir()):
        if not (d.is_dir() and (d / "SKILL.md").is_file() and d.name != "_shared"):
            continue
        if d.name in skip or skill_family(d) in skip_fam:
            continue
        out[d.name] = None if has_placeholders(d) else skill_hash(d)
    return out


def detected(entry):
    if entry["name"] in SKIP:
        return []
    if entry["name"] in ENABLE:
        return ["forced"]
    bins = [b for b in entry.get("bin", []) if shutil.which(b)]
    dirs = [d for d in entry.get("dirs", []) if expand(d).exists()]
    return bins or dirs


def targets():
    report, grouped = [], {}
    for entry in registry():
        if ONLY and entry["name"] not in ONLY:
            continue
        found = detected(entry)
        dest = expand(entry["skills"])
        report.append({"harness": entry["name"], "detected": bool(found),
                       "evidence": str(expand(found[0])) if found else "", "skills_dir": str(dest)})
        if found:
            grouped.setdefault(str(dest), []).append(entry["name"])
    return report, grouped


def installed(dest):
    """name -> hash for every skill present in a destination."""
    out = {}
    p = pathlib.Path(dest)
    if p.is_dir():
        for d in p.iterdir():
            if d.is_dir() and (d / "SKILL.md").is_file():
                out[d.name] = skill_hash(d)
    return out


def ours(dest, name):
    """Only copies this repo installed are ours; external ones say so."""
    m = pathlib.Path(dest) / name / MARKER
    return m.exists() and m.read_text().strip() == "repo"


def plan():
    skills = repo_skills()
    _, grouped = targets()
    actions = []
    for dest in grouped:
        present = installed(dest)
        for name, digest in skills.items():
            if name not in present:
                actions.append({"op": "install", "dest": dest, "skill": name})
            elif digest is not None and present[name] != digest:
                actions.append({"op": "update", "dest": dest, "skill": name})
        for name in present:
            if name not in skills and ours(dest, name):
                actions.append({"op": "prune", "dest": dest, "skill": name})
    return actions


def cmd_detect():
    report, grouped = targets()
    width = max(len(r["harness"]) for r in report)
    for r in report:
        print(f"[{'yes' if r['detected'] else ' no'}] {r['harness']:<{width}}  {r['evidence'] or '-':<28} {r['skills_dir']}")
    shared = {d: h for d, h in grouped.items() if len(h) > 1}
    if shared:
        print("\nshared targets:")
        for d, hs in shared.items():
            print(f"  {d}: {', '.join(hs)}")
    print(f"\n{len(grouped)} target directory(ies) to install into")
    return 0


def cmd_targets():
    _, grouped = targets()
    for dest, hs in grouped.items():
        print(f"{dest}\t{','.join(hs)}")
    return 0


def cmd_plan():
    actions = plan()
    print(f"repo: {len(repo_skills())} skill(s); targets: {len(targets()[1])}")
    for a in actions:
        print(f"  {a['op']:<7} {a['skill']:<24} -> {a['dest']}")
    if not actions:
        print("  nothing to do")
    return 0


def cmd_diff():
    actions = plan()
    for a in actions:
        label = "orphan" if a["op"] == "prune" else "drift"
        print(f"  {label:<6} {a['op']:<7} {a['skill']:<24} {a['dest']}")
    print(f"{len(actions)} difference(s)")
    return 1 if actions else 0


def cmd_prune():
    skills = repo_skills()
    _, grouped = targets()
    removed = 0
    for dest in grouped:
        for name in installed(dest):
            if name not in skills and ours(dest, name):
                shutil.rmtree(pathlib.Path(dest) / name, ignore_errors=True)
                print(f"  pruned {name} from {dest}")
                removed += 1
    if not removed:
        print("  nothing to prune")
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("cmd", nargs="?", default="detect",
                    choices=["detect", "targets", "plan", "diff", "prune"])
    ap.add_argument("--enable", default="")
    ap.add_argument("--skip", default="")
    ap.add_argument("--only", default="")
    a = ap.parse_args()
    ENABLE.update(x for x in a.enable.split(",") if x)
    SKIP.update(x for x in a.skip.split(",") if x)
    ONLY.update(x for x in a.only.split(",") if x)
    return {"detect": cmd_detect, "targets": cmd_targets, "plan": cmd_plan,
            "diff": cmd_diff, "prune": cmd_prune}[a.cmd]()


if __name__ == "__main__":
    sys.exit(main())
