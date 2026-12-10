# Edge cases

- **Insufficient data** (<24h of metrics for a container): skip numeric recommendations, list under
  `Insufficient data` so the user knows to re-run later.
- **Jobs / CronJobs with <3 runs in the window**: same treatment as above.
- **DaemonSets**: cost multiplier is number of nodes in the scheduling set, not `spec.replicas`.
  Recommend per-node values and multiply by the observed node count for savings.
- **Init containers**: analyze separately; flag any init container whose request exceeds 30% of the
  pod total (blocks node packing for the whole pod lifetime while only running at startup).
- **Sidecars** (`istio-proxy`, `datadog-agent`, `vault-agent`, `linkerd-proxy`, …): list under
  `Managed Sidecars — review manually`, do not emit automated recommendations.
- **Missing requests / missing limits**: highlight explicitly — these are both a cost risk
  (unbounded) and a scheduling risk (BestEffort QoS).
- **Multi-container pods**: recommend per container; do not aggregate.
- **Datadog gaps**: if a container has no metrics in Datadog (e.g. recently renamed, no agent on the
  node), say so in the report and fall back to `kubectl top` snapshot for that container with a
  warning.
- **Sensitive data**: never copy env var values, secret contents, or volume mount paths that look
  like credentials. Redact.
