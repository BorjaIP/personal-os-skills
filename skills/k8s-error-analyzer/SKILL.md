---
name: k8s-error-analyzer
description: 'Trigger: troubleshoot pods, analyze Kubernetes errors, investigate pod failures, what is wrong with my app in k8s. Reads pod logs and events (pod name or label selector) and writes an error analysis report.'
license: Apache-2.0
metadata:
  family: kubernetes
  author: "BorjaIP"
  version: "1.0"
---

## Activation Contract

Load when the user asks to analyze pod failures, troubleshoot a Kubernetes app, investigate why pods are crashing or failing, or review logs across pods and wants a report. Requires `kubectl`; verify with `kubectl version --client` and `kubectl config current-context` before starting. If `kubectl` is not available, tell the user and stop — do not guess cluster state.

## Hard Rules

- Namespace and a pod selector (name or label selector) are required inputs; ask if either is missing.
- Keep a Command Audit Trail (every `kubectl` command run, when, why) and include it in the report.
- Redact secrets, credentials, and PII from logs before they reach the report.
- After a restart, always check `--previous` logs — that's where the crash lives.
- Cover every pod matching a label selector; the same error across several pods points to a systemic issue, not a one-off.
- Quote exact error messages and stack traces as evidence for every conclusion; don't assert without showing the line.
- The report MUST start with YAML frontmatter (for Obsidian/Dataview in `ops/_index.md`) and end with a `## Related` section using unquoted body wikilinks. Never put `[[wikilinks]]` inside frontmatter — the quoted form doesn't resolve and the unquoted form breaks YAML.

## Decision Gates

| Situation | Action |
|-----------|--------|
| No logs available | Report this clearly; check whether the pod even started |
| Too many logs | Narrow with `--since` or widen `--tail`, then summarize |
| Multiple containers | Analyze each container separately |
| Init containers | Check init container logs if the pod is stuck in `Init` state |
| Sidecar containers | Don't skip sidecar logs — often a service mesh issue |
| `kubectl` not available | Inform the user with install instructions, stop |

## Execution Steps

1. Verify kubectl access (`kubectl version --client`, `kubectl config current-context`).
2. Gather pod info: `kubectl get pod(s) -n <namespace> [-l <selector>] -o wide` — capture status, restart count, node, age, ready.
3. Check events: `kubectl describe pod` per pod, looking for ImagePullBackOff, OOMKilled, probe failures, scheduling issues.
4. Retrieve logs: current + `--previous` + `--all-containers=true` as needed (`--tail=500 --timestamps` default; use `--since` for a time range).
5. Analyze: group errors by type and frequency, build a timeline, correlate with events and any preceding warnings.
6. If OOM or resource issues are suspected, check `kubectl top pod` and the pod's resource requests/limits.
7. Generate the report using `templates/report-template.md` verbatim as the structure; save per Output Contract.
8. Call `medha_add(owner="me", title=<action summary>, description=<report path> + action text)` once per Immediate Action (Priority 1) recommendation in the report, so critical pod-failure fixes survive past the one-off report.
9. Share the report path with the user, give a brief verbal summary, and highlight the most critical issues requiring immediate attention.

## Output Contract

Markdown report saved to `{{K8S_ANALYSES_DIR}}/<YYYY-MM-DD>-<namespace>-<pod-selector-sanitized>.md` (append `-HHMM` on a same-day collision). Create the directory first (`mkdir -p "{{K8S_ANALYSES_DIR}}"`). If the placeholder was not substituted at install time, fall back to `./docs/error_analyses/` and warn the user. Use `templates/report-template.md`'s structure (frontmatter through `## Related`) without dropping sections. After saving: report path, verbal summary, and any `medha_add` calls made.

## References

- `../_shared/medha-call-convention.md` — shared `medha_add` invocation shape (owner/title/description).
- `templates/report-template.md` — full report structure (frontmatter, Executive Summary through Learning Points, Related).
- `references/best-practices.md` — best practices, worked example, dependencies, notes.
