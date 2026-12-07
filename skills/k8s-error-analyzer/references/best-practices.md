# Best Practices, Worked Example, Dependencies, Notes

## Best Practices

1. **Cover every matching pod**: the same error across several pods points to a systemic issue.
2. **Check previous logs**: after a restart, `--previous` holds the crash.
3. **Include evidence**: show the actual error messages and log lines behind each conclusion.
4. **Suggest concrete fixes**, not only the problems found.

## Example Usage

User: "Analyze the failures in the api-server pods in the production namespace"

Response flow:
1. Confirm inputs: namespace=production, selector=api-server
2. Run kubectl commands to gather pod info
3. Collect logs from all api-server pods
4. Check events and resource usage
5. Analyze logs for error patterns
6. Generate comprehensive report (with YAML frontmatter)
7. Save to `{{K8S_ANALYSES_DIR}}/<YYYY-MM-DD>-production-api-server.md`
8. Present report to user and suggest promotion (triage → runbook → incident) if the issue warrants it

## Dependencies

Required:
- kubectl CLI tool
- Access to Kubernetes cluster (configured kubeconfig)
- Appropriate RBAC permissions to read pods and logs

Optional:
- jq (for JSON parsing)
- grep, awk, sed (for log analysis)

## Notes

- Always handle sensitive data appropriately (redact secrets, credentials)
- Be aware that log volumes can be large - use `--tail` to limit output
- Some errors may be transient - note if errors are ongoing vs historical
- Cross-reference pod events with log timestamps for complete picture
- Consider suggesting logging improvements if logs are insufficient
