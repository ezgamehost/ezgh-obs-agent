# Prometheus monitor discovery

Goal: scrape existing Prometheus Operator monitor resources without requiring an
Operator installation or a custom EZGH controller.

Design: use upstream Target Allocator 0.162.0 as a loopback-only sidecar in the
singleton Recreate cluster Collector. Its upstream Prometheus Operator generator
preserves monitor selectors, endpoints, relabeling, authentication and TLS. Support
ServiceMonitor, PodMonitor, Probe and ScrapeConfig with configurable label and
namespace selectors. Auto-enable when Helm discovers any supported API, with
boolean overrides for GitOps. Do not install CRDs. Adding CRDs later requires a
Helm upgrade (or explicit enable and pod restart). Metrics disabled disables this
feature. It works independently of cluster-state collection.

Alternatives considered: a custom CRD translator would duplicate protocol logic;
a second full collector distribution would duplicate export/runtime plumbing.
The loopback allocator retains the existing pinned Collector and export queues.
Credentials are served only on 127.0.0.1; arbitrary filesystem references from
monitors are denied. Read-only API discovery and monitor/Secret access are added
only to the singleton, never the node agents. Secret watches can be scoped to an
explicit namespace list, with namespaced Roles instead of cluster-wide Secret RBAC.

Implementation and verification:
- [x] Add chart tests for absent/present APIs, overrides, singleton isolation,
  selectors, RBAC, credentials and metrics/cluster-state toggles; observe failure.
- [x] Implement helpers, values/schema, allocator sidecar/config and Prometheus
  receiver pipeline. Preserve metrics' Prometheus job/instance identity.
- [x] Validate configurations with the pinned Collector; extend real kind smoke
  coverage with upstream CRDs, ServiceMonitor/PodMonitor endpoints and relabeling.
- [x] Update README/design and chart version, run chart/integration/package checks,
  review the diff, commit and push. No production deployment or release tag.

Local validation: 34 chart tests, 3 real Collector integration tests, 17 config
variants, strict Helm lint, shell syntax and chart packaging pass. Pinned allocator
image starts with the documented flags. Full Kubernetes discovery runs in CI;
kind is not installed locally. Performance not re-measured.
