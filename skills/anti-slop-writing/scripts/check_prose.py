#!/usr/bin/env python3
"""Count the countable AI tells in a prose file. Exit 1 when a hard rule fires.

Hard rules (exit 1): comma before "and", em dash, curly quotes.
Soft rules (reported, exit 0 unless --strict): vocabulary, parallelism, signposting,
run-of-three, bold-first bullets, title-case headings.

Usage: python3 check_prose.py FILE [--strict] [--json]
"""
import argparse
import json
import pathlib
import re
import sys

HARD = {
    "comma_before_and": re.compile(r",\s+and\b"),
    "em_dash": re.compile(r"\u2014"),
    "curly_quotes": re.compile(r"[\u2018\u2019\u201c\u201d]"),
}

VOCAB = [
    # 2023 - mid 2024
    "delve", "tapestry", "testament", "pivotal", "underscore", "meticulously",
    "intricate", "interplay", "garner", "bolster", "boasts", "vibrant", "enduring",
    # mid 2024 - 2026
    "align with", "fostering", "showcasing", "highlighting", "emphasizing",
    "landscape", "realm", "seamless", "robust", "leverage", "harness", "streamline",
    "unlock", "holistic", "multifaceted", "quietly", "dependable", "steadfast",
]

PATTERNS = {
    "negative_parallelism": [
        r"\bnot\s+(?:just|only|merely)\b",
        r"\bnot\s+\w+[,\s]+but\b",
        r"\brather\s+than\b",
        r"\bless\s+like\b",
    ],
    "copula_avoidance": [
        r"\bserves?\s+as\b", r"\bstands?\s+as\b", r"\bmarks?\s+(?:a|an)\b",
        r"\brepresents?\s+(?:a|an)\b", r"\bboasts?\b", r"\bfeatures?\s+(?:a|an)\b",
    ],
    "signposting": [
        r"\bit(?:'|i)s worth noting\b", r"\bin conclusion\b", r"\bto sum up\b",
        r"\blet(?:'|i)s (?:dive|unpack|break|explore)\b", r"\bhere(?:'|i)s the (?:thing|kicker)\b",
        r"\bat its core\b", r"\bthe real question is\b",
    ],
    "vague_attribution": [
        r"\bexperts? (?:argue|say|believe)\b", r"\bobservers?\b",
        r"\bseveral (?:publications|sources|studies)\b", r"\bit is (?:said|believed)\b",
    ],
    "significance": [
        r"\bpivotal (?:moment|role)\b", r"\b(?:rich|vibrant) (?:tapestry|heritage)\b",
        r"\bcontribut(?:e|es|ing) to the\b", r"\b(?:highlight|underscor|reflect)\w*\s+(?:its|the|broader)\b",
        r"\bdespite (?:its|these|the) challenges\b", r"\bnestled (?:in|within)\b",
    ],
    "meta": [
        r"\bas of my last (?:update|knowledge)\b", r"\bi hope this helps\b",
        r"\bgreat question\b", r"\bimagine a world where\b", r"\bin today(?:'|i)s (?:rapidly|ever)",
    ],
}

TITLE_CASE_HEADING = re.compile(r"^#{1,6}\s+(.+)$", re.M)
BOLD_BULLET = re.compile(r"^\s*[-*]\s+\*\*[^*]+\*\*", re.M)
CODE_FENCE = re.compile(r"```.*?```", re.S)
INLINE_CODE = re.compile(r"`[^`\n]+`")


def is_title_case(text):
    words = [w for w in re.findall(r"[A-Za-z][A-Za-z'-]*", text)]
    if len(words) < 3:
        return False
    small = {"a", "an", "the", "of", "in", "on", "at", "for", "to", "and", "or", "with", "vs"}
    caps = sum(1 for w in words if w[0].isupper() and w.lower() not in small)
    return caps >= max(3, len(words) - 1)


def scan(text):
    body = CODE_FENCE.sub("", text)
    body = INLINE_CODE.sub("code", body)  # a word, so a series keeps its commas anchored
    # A lone em dash as a table cell means "not applicable", not a prose dash.
    body = "\n".join(l for l in body.split("\n") if not re.search(r"\|\s*\u2014\s*\|", l))
    low = body.lower()
    findings = {}
    for name, rx in HARD.items():
        hits = [m.group(0) for m in rx.finditer(body)]
        if hits:
            findings[name] = {"count": len(hits), "hard": True, "samples": hits[:5]}

    vocab_hits = {}
    for word in VOCAB:
        n = len(re.findall(r"\b" + re.escape(word) + r"\b", low))
        if n:
            vocab_hits[word] = n
    if vocab_hits:
        findings["ai_vocabulary"] = {
            "count": sum(vocab_hits.values()),
            "hard": False,
            "samples": sorted(vocab_hits.items(), key=lambda kv: -kv[1])[:8],
        }

    for name, rxs in PATTERNS.items():
        hits = []
        for rx in rxs:
            hits.extend(m.group(0).strip() for m in re.finditer(rx, body, re.I))
        if hits:
            findings[name] = {"count": len(hits), "hard": False, "samples": hits[:5]}

    heads = [h for h in TITLE_CASE_HEADING.findall(body) if is_title_case(h)]
    if heads:
        findings["title_case_headings"] = {"count": len(heads), "hard": False, "samples": heads[:3]}

    bold = BOLD_BULLET.findall(body)
    if len(bold) >= 2:
        findings["bold_first_bullets"] = {"count": len(bold), "hard": False, "samples": [b.strip()[:60] for b in bold[:3]]}

    return findings


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("file")
    ap.add_argument("--strict", action="store_true", help="exit 1 on soft findings too")
    ap.add_argument("--json", action="store_true")
    args = ap.parse_args()

    path = pathlib.Path(args.file)
    if not path.exists():
        print(f"no such file: {path}", file=sys.stderr)
        return 2
    text = path.read_text(encoding="utf-8", errors="ignore")
    findings = scan(text)
    hard = [k for k, v in findings.items() if v["hard"]]

    if args.json:
        print(json.dumps({"file": str(path), "hard": hard, "findings": findings}, indent=2, ensure_ascii=False))
    else:
        words = len(text.split())
        print(f"{path}: {words} words, {len(hard)} hard rule(s), {len(findings) - len(hard)} soft pattern(s)")
        for name, v in findings.items():
            flag = "HARD" if v["hard"] else "soft"
            print(f"  [{flag}] {name}: {v['count']}")
            for s in v["samples"]:
                print(f"         - {s}")
        if not findings:
            print("  clean")

    if hard or (args.strict and findings):
        return 1
    return 0


if __name__ == "__main__":
    sys.exit(main())
