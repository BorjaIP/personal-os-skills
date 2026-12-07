# Worked example

User: *"Optimize cost for namespace `payments-staging` with Balanced policy."*

Response flow:
1. Confirm inputs: `namespace=payments-staging`, `selector=<all>`, `lookback=7d`, `policy=Balanced`.
2. Verify `kubectl` context and that Datadog MCP tools are loaded.
3. Inventory namespace — record counts (Execution Step 3).
4. Read declared resources + LimitRange/ResourceQuota (Execution Step 4).
5. Pull 7d metrics via Datadog MCP (Execution Step 5).
6. Compute recommendations per policy with OOM/throttle overrides (Execution Step 6).
7. Classify, run HPA analysis, compute savings (Execution Step 6).
8. Write report with YAML frontmatter to `{{K8S_COST_ANALYSES_DIR}}/2026-04-21-payments-staging.md`.
9. Present the report to the user and surface top 3 wins and top 3 risks verbally.
10. If ≥2 reports already exist for this namespace in 14d, suggest promotion to a runbook.

## Best practices

1. **Percentiles over averages**: use p95 for requests and p99 for limits — averages hide bursts
   that cause throttling and OOM.
2. **Risk beats savings**: if OOM or throttling is confirmed, bump the policy for that container and
   accept the cost increase.
3. **Savings are estimates**: include the pricing assumptions used (`€/vCPU/month`, `€/GiB/month`)
   in the report footer.

## Notes

- Pricing defaults are rough approximations for AWS EKS `eu-west-1` on-demand. Override via env vars
  for other clouds / regions / Savings Plans.
- The skill does NOT apply any changes automatically — it only produces recommendations, YAML
  snippets, and `kubectl` commands. Humans / PRs apply them.
- This skill covers workload right-sizing (PerfectScale Podfit equivalent). Node-level / cluster-level
  right-sizing (Infrafit equivalent) is out of scope.

## Dependencies

Required:
- `kubectl` with cluster context and RBAC to read deployments, statefulsets, daemonsets, cronjobs,
  jobs, pods, hpa, scaledobjects, limitranges, resourcequotas.
- Datadog MCP server `plugin-datadog-datadog` configured and authenticated against an org that
  collects the target cluster.

Optional:
- `jq` for `-o json` parsing.
- KEDA installed in the cluster (for `scaledobject` inspection).
