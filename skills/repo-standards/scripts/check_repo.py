#!/usr/bin/env python3
"""Deterministic checks for Borja's repo rules.

  python3 check_repo.py [PATH] [--max-lines N] [--json] [--only comments|size|layout]

Hard failures (exit 1): file over the line cap, a code comment without a tool
allowance, an import across a forbidden boundary declared in repo-rules.json.
Soft signals: a flat src/, a one-file folder, a utils/helpers/misc folder.
"""
import argparse
import json
import pathlib
import re
import sys

SKIP_DIRS = {".git", "node_modules", "dist", "build", ".next", "target", "vendor",
             "__pycache__", ".venv", "venv", ".mypy_cache", ".ruff_cache", "coverage",
             ".pytest_cache", "site-packages", "migrations", "generated", "public",
             "themes", "static/dist", "out", ".output"}
LANGS = {".py": "python", ".ts": "ts", ".tsx": "ts", ".js": "js", ".jsx": "js",
         ".go": "go", ".rs": "rust"}
ALLOW_COMMENT = re.compile(
    r"(#!|noqa|type:|pylint:|eslint-|prettier-|@ts-|istanbul|c8 ignore|@vitest|@jest|"
    r"//go:|\bcopyright\b|\bspdx-license-identifier\b|^\s*/?[*/]\s*license\b)", re.I)
DOC_COMMENT = re.compile(r"^\s*(///|//!|##\s)")
STRINGY = re.compile(r"('(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\"|`(?:[^`\\]|\\.)*`)", re.S)


def strip_strings(line):
    return STRINGY.sub("\"\"", line)


def comment_lines(text, lang):
    out = []
    block = False
    for i, raw in enumerate(text.splitlines(), 1):
        line = raw.strip()
        if not line:
            continue
        if block:
            out.append(i)
            block = "*/" not in line
            continue
        code = strip_strings(line)
        starts = code.lstrip()
        if starts.startswith("/*"):
            block = "*/" not in starts
            out.append(i)
            continue
        if lang in ("python",) and starts.startswith("#"):
            out.append(i)
            continue
        if lang in ("ts", "js", "go", "rust") and starts.startswith("//"):
            if DOC_COMMENT.match(starts) or ALLOW_COMMENT.search(starts):
                continue
            # trailing // after code is a comment too
            out.append(i)
            continue
        if lang in ("ts", "js", "go") and "//" in code and not code.lstrip().startswith("//"):
            tail = code.split("//", 1)[1]
            if not ALLOW_COMMENT.search(tail):
                out.append(i)
    return [n for n in out if not ALLOW_COMMENT.search(text.splitlines()[n - 1])]


def walk(root):
    for p in root.rglob("*"):
        if any(part in SKIP_DIRS for part in p.parts):
            continue
        if p.is_file() and p.suffix in LANGS and ".min." not in p.name and not p.name.endswith(".d.ts"):
            yield p


def load_boundaries(root):
    cfg = root / "repo-rules.json"
    if not cfg.exists():
        return []
    try:
        return json.loads(cfg.read_text()).get("forbid", [])
    except Exception:
        return []


def find_imports(path, root, lang):
    text = path.read_text(errors="ignore")
    if lang == "python":
        return re.findall(r"^\s*(?:from|import)\s+([\w.]+)", text, re.M)
    if lang in ("ts", "js"):
        return re.findall(r"(?:from\s+|require\()\s*['\"]([^'\"]+)", text)
    if lang == "go":
        return re.findall(r'^\s*(?:[\w.]+\s+)?"([^"\s]+)"', text, re.M)
    return re.findall(r"^\s*use\s+([\w:]+)", text, re.M)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("path", nargs="?", default=".")
    ap.add_argument("--max-lines", type=int, default=300)
    ap.add_argument("--json", action="store_true")
    ap.add_argument("--only", choices=["comments", "size", "layout"])
    a = ap.parse_args()
    root = pathlib.Path(a.path).resolve()
    hard, soft = [], []
    files = list(walk(root))
    per_file = []
    for f in files:
        lang = LANGS[f.suffix]
        text = f.read_text(errors="ignore")
        n = len(text.splitlines())
        rel = str(f.relative_to(root))
        per_file.append({"path": rel, "lines": n, "lang": lang})
        if a.only in (None, "size") and n > a.max_lines:
            hard.append({"kind": "too_long", "path": rel, "lines": n, "max": a.max_lines})
        if a.only in (None, "comments"):
            cl = comment_lines(text, lang)
            if cl:
                hard.append({"kind": "comment", "path": rel, "count": len(cl), "first": cl[:5]})

    if a.only in (None, "layout"):
        src = root / "src"
        if src.is_dir():
            loose = [p.name for p in src.iterdir() if p.is_file() and p.suffix in LANGS]
            if len(loose) > 20:
                soft.append({"kind": "flat_src", "count": len(loose), "sample": loose[:8]})
            for d in src.iterdir():
                if d.is_dir():
                    kids = [p for p in d.rglob("*") if p.is_file() and p.suffix in LANGS]
                    if len(kids) == 1:
                        soft.append({"kind": "one_file_folder", "path": str(d.relative_to(root))})
                    if d.name in {"utils", "helpers", "misc", "common", "lib"}:
                        soft.append({"kind": "vague_folder", "path": str(d.relative_to(root))})

        for rule in load_boundaries(root):
            src_dir, dst_dir = rule.get("from", "").strip("/"), rule.get("to", "").strip("/")
            for f in files:
                rel = str(f.relative_to(root))
                if not rel.startswith(src_dir):
                    continue
                for imp in find_imports(f, root, LANGS[f.suffix]):
                    if dst_dir.split("/")[-1] in imp:
                        hard.append({"kind": "forbidden_import", "path": rel, "import": imp, "to": dst_dir})

    result = {
        "root": str(root),
        "files_scanned": len(files),
        "hard": hard,
        "soft": soft,
        "worst": sorted(per_file, key=lambda r: -r["lines"])[:5],
    }
    if a.json:
        print(json.dumps(result, indent=2))
    else:
        print(f"{len(files)} files scanned in {root}")
        print(f"hard: {len(hard)}  soft: {len(soft)}")
        for h in hard[:25]:
            if h["kind"] == "too_long":
                print(f"  LONG  {h['path']}  {h['lines']} > {h['max']}")
            elif h["kind"] == "comment":
                print(f"  COMMENT {h['path']}  {h['count']} lines {h['first']}")
            else:
                print(f"  IMPORT {h['path']} -> {h['to']} ({h['import']})")
        for s in soft[:10]:
            print(f"  soft  {s}")
    return 1 if hard else 0


if __name__ == "__main__":
    sys.exit(main())
