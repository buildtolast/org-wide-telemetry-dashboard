# Terraform: dashboard + SLOs

Requires `DD_API_KEY` and `DD_APP_KEY` in the environment (the Datadog
Terraform provider reads them automatically) plus optionally `DD_SITE` if
not using `datadoghq.com`.

```bash
cd infra/terraform
terraform init
terraform plan
terraform apply
```

Health monitors backing the two SLOs are intentionally read-only: no
notification handle is configured, so this stack can run unattended without
paging anyone (see docs/adr/0003).

The dashboard and SLO queries sum across 6 per-stack APM metric families
(`local.trace_metric_families` in slo.tf) rather than one shared family —
verified against real traffic from the running compose stack:

| Stack                    | Metric family            |
| ------------------------ | ------------------------- |
| Node (both apps)          | `trace.express.request.*` |
| Python (both apps)        | `trace.fastapi.request.*` |
| Java (both apps)          | `trace.servlet.request.*` |
| Go (both apps)            | `trace.http.request.*`    |
| Rust `rust-service`       | `trace.work.*`            |
| Rust `rust-worker`        | `trace.run.*`             |

Each service's data lands in exactly one family, so summing all 6 (grouped
by `{service}`) merges cleanly into one per-service breakdown with no
double-counting. If a stack's span-naming convention changes later (e.g. a
library upgrade renames the root span), re-verify with a metrics query like:

```
GET /api/v1/query?query=sum:trace.<family>.hits{env:<env>} by {service}.as_count()
```

and update `local.trace_metric_families` in slo.tf accordingly.
