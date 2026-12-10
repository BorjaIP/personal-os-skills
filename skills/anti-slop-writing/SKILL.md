---
name: anti-slop-writing
description: 'Trigger: "write a post", "draft this", "README", "report", "tweet", "does this sound like AI". Write-time rules against AI prose: no comma before and, no em dashes, no inflated significance, no signposting, plus a checker that counts the mechanical tells.'
license: Apache-2.0
metadata:
  family: engineering
  author: "BorjaIP"
  version: "1.0"
---

# Anti-slop writing

The rules to hold **while drafting** anything a person will read: blog posts, tweets and threads, engineering reports, incident reviews, READMEs, PR descriptions, commit messages, docs, proposals, replies. It is the write-time companion to `humanizer`, which is the edit-time pass over text that already exists.

Both skills come from the same evidence base: Wikipedia's *Signs of AI writing*, the Tropes directory, Graphite's 100,000-article corpus study and Hollis Robbins' essay. The full catalogue with sources lives in `references/patterns.md`.

## When to Use

- Writing or outlining a post, tweet, thread, report, README, spec, release note, PR body or commit message.
- Turning notes, a transcript or a diff into prose for someone else.
- Reviewing your own draft before it ships.
- **Not** for: code, configs, data files, or rewriting a finished text someone else wrote (use `humanizer` for that; it has 34 worked before/after rewrites).

Do not treat this as a detector. Nothing here proves a text is model-written. The tells are **density and co-occurrence**, and they drift by model version.

## Non-negotiables for this user

1. **Never a comma before "and".** Not in series, not between clauses, not anywhere. `grep -c ', and'` must return 0 before delivery.
2. **No em dashes.** He rejects the paragraph even when the grammar is fine. Rewrite the sentence (colon, full stop, parentheses); do not swap the dash for a comma and keep the run-on. `grep -c '—'` must return 0.
3. Notes and published prose are in **English**; talk to him in **Spanish**.
4. His posts are plain, short and concrete. No manifesto voice, no manifesto closers, no slogan lines.

## Before writing: three decisions

1. **One point.** Write it in a single sentence first. If it takes two sentences it is two posts.
2. **The evidence.** What did you measure, read, run or see? A number, a command output, a file path, a quote with a date. Anything without evidence becomes a claim, and claims need a named source or a cut.
3. **The reader.** What do they already know? Skip the definition they know, keep the one they do not.

If those three are missing, drafting produces exactly the text this skill exists to prevent.

## While writing

| Rule | Why |
|---|---|
| Open with the point, not with what you are about to say | Announce-then-answer ("Two constraints shape the design") is the strongest structural tell |
| No section that summarises a section, and no "In conclusion" | Fractal summaries and signposted conclusions come from template writing |
| Name the source, or cut the sentence | "Experts argue", "observers note", "several publications" for one person is the most common content tell |
| Every abstraction gets a concrete instance | One number, one name, one date. Without it the sentence says nothing |
| Use "is", "has", "does" | "Serves as", "stands as", "represents", "boasts" exist to avoid a plain verb |
| One idea per sentence, and vary the length | Uniform rhythm reads as generated |
| No "not just X but Y" unless the contrast is the point | It is the single most identified tell, and it manufactures profundity |
| Stop when the answer is given | No tie-back, no reassurance kicker, no restating the question |
| Do not narrate the writing | "What this changes is smaller than it appears" is chain-of-thought residue |

## Format profiles

**Blog post / article.** One idea, evidence in the middle, ending that lands on a fact or a question. Headings in sentence case. No "Challenges and future prospects" section. Link the source instead of paraphrasing authority.

**X post / thread.** One claim per post, no thread that restates the first post four times. Concrete number or screenshot beats adjectives. No "🧵" preamble, no "Here's what I learned" opener, no closing "What do you think?".

**Engineering report / incident review.** Timeline with timestamps, what broke, what the evidence was, what changed, what is still unknown. Unknowns stay unknown: no "despite these challenges, the system continues to thrive".

**README.** What it is in one line, install command that runs, one usage example that runs, what it does not do, where to read more. No badges wall, no feature grid with bolded labels, no "Why choose X".

**PR body / commit message.** What changed and why, one line per idea, verification (command and result). No "This PR aims to comprehensively...".

**Docs / spec.** Present tense, second person, numbered steps with a verifiable end state per step. No motivational framing.

**Email / Slack.** The ask in the first sentence. Context after. No "I hope this finds you well".

## The check before delivery

Run the mechanical pass, then read the text aloud.

```bash
python3 scripts/check_prose.py <file.md>
```

It flags the countable things: commas before "and", em dashes, curly quotes, title-case headings, bold-first bullets, banned vocabulary by era, negation parallelism, copula avoidance, signposting and the vague-attribution family. Fix what it reports, or decide per line why it stays. Then:

1. Read it aloud. Every sentence that needs a breath in the wrong place, or that you would not say to a colleague, gets rewritten.
2. Ask once: **"What makes this obviously AI generated?"** Answer in three bullets, fix them.
3. Check the hard rules: `grep -c ', and'` and `grep -c '—'` both 0.

The script exits 1 only on the hard rules. The soft findings are prompts, not verdicts: a bold-first list or one "harness" can stay if it earns its place. It ignores fenced code, inline code and a lone em dash used as a table cell for "not applicable".

If the text already exists and needs a deep rewrite, hand it to `humanizer`, which carries 34 worked examples and the per-vendor vocabulary in its own reference file on modern tells.

## Pitfalls

- **Over-correction is its own tell.** Stripping every dash, every tricolon and every "however" produces flat, frightened prose. The target is a person writing with opinions, not text run through a filter.
- **The em dash is no longer a detector.** Since late 2026 GPT and Gemini use fewer than humans and Claude matches the human rate. It stays banned here as a style rule for this user, not as evidence.
- **The vocabulary moves.** "Delve" was the 2023 tell, "quietly" and "dependable" are the 2026 ones. `references/patterns.md` has the eras; do not quote a word list from memory.
- **A statistic you did not measure is a tell too.** Named people and study citations invented to look grounded are worse than vagueness.
- **Template boilerplate counts.** A checkbox line copied verbatim from an issue or PR template can
  carry `, and` inside it. Rephrase it into two sentences; do not exempt it because it is not your
  words. Template field names ("Problem or Use Case") trip the title-case check and stay as they are:
  the form owns those strings.
- **Do not apply this to machine-owned files**: transcripts, JSON, lockfiles, generated docs. It is for
  prose meant for humans.

## Verification

- [ ] `check_prose.py` reports 0 hard-rule hits (`, and`, `—`), exit 0
- [ ] The first sentence contains the point
- [ ] Every claim has a name, a number, a date or a link
- [ ] No section restates another section, and the last paragraph is not a summary
- [ ] Read aloud once, start to finish
- [ ] For anything published under his name: he reads it before it ships
