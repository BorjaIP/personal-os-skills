# Further reading & inspiration

Methodology and vocabulary are borrowed from PerfectScale's Podfit. Canonical references:

- [PerfectScale — Podfit (vertical pod right-sizing)](https://docs.perfectscale.io/visibility-and-optimization/podfit-or-vertical-pod-right-sizing) — recommendations table, Waste/Risk categories, Zoom-in view.
- [PerfectScale — Optimization Policy customization](https://docs.perfectscale.io/customize-workflow/optimization-policy-customization) — formal definition of the 4 policies, independent CPU/memory policies.
- [PerfectScale — HPA view](https://docs.perfectscale.io/visibility-and-optimization/podfit-or-vertical-pod-right-sizing#hpa-view) — Red/Yellow/OK thresholds for HPA utilisation.
- [PerfectScale — LimitRange and ResourceQuota](https://docs.perfectscale.io/visibility-and-optimization/podfit-or-vertical-pod-right-sizing/limitrange-and-resourcequota) — how recommendations respect namespace caps.
- [PerfectScale — Muted workload](https://docs.perfectscale.io/visibility-and-optimization/podfit-or-vertical-pod-right-sizing/muted-workload) — workloads excluded from the analysis (use `selector` locally to achieve the same effect).

Official Kubernetes docs:

- [Resource Management for Pods and Containers](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)
- [Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- [Vertical Pod Autoscaler](https://github.com/kubernetes/autoscaler/tree/master/vertical-pod-autoscaler)
- [LimitRange](https://kubernetes.io/docs/concepts/policy/limit-range/) / [ResourceQuota](https://kubernetes.io/docs/concepts/policy/resource-quotas/)

See `../../../docs/k8s-optimizer-cost.md` for the human-facing guide with policy decision tree and
worked examples.
