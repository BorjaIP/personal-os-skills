# Datadog query catalogue

Window = `lookback` (default `7d`), tagged by `kube_namespace` and `kube_container_name`. Substitute
`<ns>` and `<c>` per container. Use the tool names and argument schemas declared by the
`plugin-datadog-datadog` MCP server (see Hard Rules in `../SKILL.md`).

| Purpose | Example query |
|---|---|
| CPU usage distribution | `p90:kubernetes.cpu.usage.total{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}` |
| CPU usage distribution | `p95:kubernetes.cpu.usage.total{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}` |
| CPU usage distribution | `p99:kubernetes.cpu.usage.total{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}` |
| CPU usage peak | `max:kubernetes.cpu.usage.total{kube_namespace:<ns>,kube_container_name:<c>}` |
| Memory distribution | `p90/p95/p99:kubernetes.memory.working_set{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}` |
| Memory peak | `max:kubernetes.memory.working_set{kube_namespace:<ns>,kube_container_name:<c>}` |
| Declared requests | `avg:kubernetes.cpu.requests{...}`, `avg:kubernetes.memory.requests{...}` |
| Declared limits | `avg:kubernetes.cpu.limits{...}`, `avg:kubernetes.memory.limits{...}` |
| Restart pressure | `sum:kubernetes.containers.restarts{...}` |
| OOM events | `sum:kubernetes.containers.last_state.terminated{reason:oomkilled,kube_namespace:<ns>,kube_container_name:<c>}` |
| CPU throttling | `avg:kubernetes.cpu.cfs.throttled.seconds{...}` and `avg:kubernetes.cpu.cfs.periods{...}` — compute `throttled_ratio = throttled_seconds / (periods * 0.1)` |
| Replicas observed | `avg/max:kubernetes_state.deployment.replicas_available{kube_namespace:<ns>,kube_deployment:<d>}` |

## Appendix: full queries

```
# CPU usage p95 per pod, last 7d
p95:kubernetes.cpu.usage.total{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}

# Memory working_set p99 per pod, last 7d
p99:kubernetes.memory.working_set{kube_namespace:<ns>,kube_container_name:<c>} by {pod_name}

# CPU throttling ratio, last 7d
avg:kubernetes.cpu.cfs.throttled.seconds{kube_namespace:<ns>,kube_container_name:<c>}
  / (avg:kubernetes.cpu.cfs.periods{kube_namespace:<ns>,kube_container_name:<c>} * 0.1)
```

## Namespace/declared-resources commands

```bash
kubectl get deployments,statefulsets,daemonsets,cronjobs,jobs,hpa,scaledobjects,pdb \
  -n <namespace> -l <selector> -o wide

kubectl get pods -n <namespace> -l <selector> -o wide

kubectl get <kind> <name> -n <namespace> -o json | \
  jq '.spec.template.spec.containers[] | {name, resources}'

kubectl get limitrange,resourcequota -n <namespace> -o yaml

kubectl get hpa -n <namespace> -o yaml
kubectl get scaledobject -n <namespace> -o yaml    # if KEDA installed
```

For DaemonSets use `.spec.template`; for CronJobs use `.spec.jobTemplate.spec.template.spec.containers`.
Always record `initContainers` separately.
