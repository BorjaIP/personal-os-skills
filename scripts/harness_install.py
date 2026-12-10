#!/usr/bin/env python3
"""Detect the agent harnesses on this machine and install the skills into each.

    python3 scripts/harness_install.py detect          # what is here
    python3 scripts/harness_install.py plan            # what would change
    python3 scripts/harness_install.py apply           # copy + write state
    python3 scripts/harness_install.py diff            # drift, exit 1 if any
    python3 scripts/harness_install.py prune           # remove skills the repo dropped

Every copy is a copy: no symlinks, so a harness never depends on this repo
living at the same path. State records a hash per skill, which is what makes
diff and prune possible without a link to inspect.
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
STATE = pathlib.Path(os.environ.get("XDG_CONFIG_HOME", pathlib.Path.home() / ".config")) / "personal-os-skills" / "state.json"
ENABLE = set()
SKIP = set()
ONLY = set()


def expand(p):
    return pathlib.Path(os.path.expanduser(p))


def registry():
    return json.loads(REGISTRY.read_text())


def load_state():
    try:
        return json.loads(STATE.read_text())
    except (OSError, ValueError):
        return {"installed": {}}


def save_state(state):
    STATE.parent.mkdir(parents=True, exist_ok=True)
    STATE.write_text(json.dumps(state, indent=2, sort_keys=True) + "\n")


def skill_hash(path):
    h = hashlib.sha256()
    for f in sorted(p for p in path.rglob("*") if p.is_file() and p.name != ".personal-os-skill"):
        h.update(str(f.relative_to(path)).encode())
        h.update(f.read_bytes())
    return h.hexdigest()[:16]


def skill_family(path):
    m = re.search(r"^\s+family:\s*[\"']?([\w-]+)", (path / "SKILL.md").read_text(errors="ignore"), re.M)
    return m.group(1) if m else "other"


def selection():
    """The per-machine profile install.sh saves in skills.env."""
    env = STATE.parent / "skills.env"
    skip, skip_fam = set(), set()
    if env.exists():
        for line in env.read_text().splitlines():
            if line.startswith("SKILL_SKIP="):
                skip = {x for x in line.split("=", 1)[1].strip('"').split(",") if x}
            elif line.startswith("SKILL_SKIP_FAMILIES="):
                skip_fam = {x for x in line.split("=", 1)[1].strip('"').split(",") if x}
    return skip, skip_fam


def has_placeholders(path):
    for f in path.rglob("*"):
        if f.is_file() and "{{" in f.read_text(errors="ignore"):
            return True
    return False


def repo_skills():
    """name -> hash, or None for skills that install.sh renders per machine."""
    out = {}
    if not SKILLS.is_dir():
        return out
    skip, skip_fam = selection()
    for d in sorted(SKILLS.iterdir()):
        if not (d.is_dir() and (d / "SKILL.md").is_file() and d.name != "_shared"):
            continue
        if d.name in skip or skill_family(d) in skip_fam:
            continue
        out[d.name] = None if has_placeholders(d) else skill_hash(d)
    return out


def detected(entry, enable=(), skip=()):
    if entry["name"] in skip:
        return []
    if entry["name"] in enable:
        return ["forced"]
    bins = [b for b in entry.get("bin", []) if shutil.which(b)]
    dirs = [d for d in entry.get("dirs", []) if expand(d).exists()]
    return bins or dirs


def targets(enable=None, skip=None, only=None):
    enable = ENABLE if enable is None else enable
    skip = SKIP if skip is None else skip
    only = ONLY if only is None else only
    """Unique skill directories, each with the harnesses that write there."""
    grouped = {}
    report = []
    for entry in registry():
        if only and entry["name"] not in only:
            continue
        found = detected(entry, enable, skip)
        dest = expand(entry["skills"])
        report.append({"harness": entry["name"], "detected": bool(found),
                       "evidence": str(expand(found[0])) if found else "", "skills_dir": str(dest),
                       "note": entry.get("note", "")})
        if found:
            grouped.setdefault(str(dest), []).append(entry["name"])
    return report, grouped


def plan():
    skills = repo_skills()
    state = load_state()
    _, grouped = targets()
    actions = []
    for dest, harnesses in grouped.items():
        destp = pathlib.Path(dest)
        installed = state["installed"].get(dest, {})
        present = {}
        if destp.is_dir():
            for d in destp.iterdir():
                if d.is_dir() and (d / "SKILL.md").is_file():
                    present[d.name] = skill_hash(d)
        for name, digest in skills.items():
            if name not in present:
                actions.append({"op": "install", "dest": dest, "skill": name, "harnesses": harnesses})
            elif digest is not None and present[name] != digest:
                actions.append({"op": "update", "dest": dest, "skill": name, "harnesses": harnesses})
        for name in installed:
            if name not in skills:
                actions.append({"op": "prune", "dest": dest, "skill": name, "harnesses": harnesses})
    return actions


def apply():
    state = load_state()
    skills = repo_skills()
    _, grouped = targets()
    done = 0
    for dest in grouped:
        destp = pathlib.Path(dest)
        destp.mkdir(parents=True, exist_ok=True)
        entry = state["installed"].setdefault(dest, {})
        for name, digest in skills.items():
            dst = destp / name
            if dst.exists():
                shutil.rmtree(dst)
            shutil.copytree(SKILLS / name, dst)
            entry[name] = digest or "rendered"
            done += 1
            print(f"  copy {name} -> {dst}")
        for stale in [n for n in entry if n not in skills]:
            shutil.rmtree(destp / stale, ignore_errors=True)
            del entry[stale]
            print(f"  prune {stale} <- {destp}")
    save_state(state)
    return done


def cmd_targets():
    """machine-readable: dest<TAB>harness,harness, one line per target."""
    _, grouped = targets()
    for dest, hs in grouped.items():
        print(f"{dest}\t{','.join(hs)}")
    return 0


def cmd_detect():
    report, grouped = targets()
    width = max(len(r["harness"]) for r in report)
    for r in report:
        mark = "yes" if r["detected"] else " no"
        print(f"[{mark}] {r['harness']:<{width}}  {r['evidence'] or '-':<28} {r['skills_dir']}")
    print()
    shared = {d: h for d, h in grouped.items() if len(h) > 1}
    if shared:
        print("shared targets:")
        for d, hs in shared.items():
            print(f"  {d}: {', '.join(hs)}")
    print(f"\n{len(grouped)} target directory(ies) to install into")
    return 0


def cmd_plan():
    actions = plan()
    skills = repo_skills()
    _, grouped = targets()
    print(f"repo: {len(skills)} skill(s); targets: {len(grouped)}")
    for a in actions:
        print(f"  {a['op']:<7} {a['skill']:<22} -> {a['dest']}  ({', '.join(a['harnesses'])})")
    if not actions:
        print("  nothing to do")
    return 0


def cmd_diff():
    actions = [a for a in plan() if a["op"] != "prune"]
    prunes = [a for a in plan() if a["op"] == "prune"]
    for a in actions:
        print(f"  drift {a['op']:<7} {a['skill']:<22} {a['dest']}")
    for a in prunes:
        print(f"  orphan        {a['skill']:<22} {a['dest']}")
    print(f"{len(actions) + len(prunes)} difference(s)")
    return 1 if actions or prunes else 0


def cmd_apply():
    n = apply()
    print(f"installed {n} skill(s)")
    return 0


def cmd_prune():
    state = load_state()
    skills = repo_skills()
    for dest, entry in state["installed"].items():
        for stale in [n for n in entry if n not in skills]:
            shutil.rmtree(pathlib.Path(dest) / stale, ignore_errors=True)
            del entry[stale]
            print(f"  pruned {stale} from {dest}")
    save_state(state)
    return 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("cmd", nargs="?", default="detect",
                    choices=["detect", "targets", "plan", "apply", "diff", "prune"])
    ap.add_argument("--enable", default="", help="comma list: treat as installed")
    ap.add_argument("--skip", default="", help="comma list: ignore even if installed")
    ap.add_argument("--only", default="", help="comma list: only these harnesses")
    a = ap.parse_args()
    ENABLE.update(x for x in a.enable.split(",") if x)
    SKIP.update(x for x in a.skip.split(",") if x)
    ONLY.update(x for x in a.only.split(",") if x)
    return {"detect": cmd_detect, "targets": cmd_targets, "plan": cmd_plan, "apply": cmd_apply,
            "diff": cmd_diff, "prune": cmd_prune}[a.cmd]()


if __name__ == "__main__":
    sys.exit(main())
