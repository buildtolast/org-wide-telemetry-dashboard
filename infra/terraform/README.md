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

The dashboard's queries assume Datadog's generic APM metric family
(`trace.http.request.{hits,errors,duration}`). Once the compose stack is
running and producing real traffic, verify these against Datadog's Metrics
Explorer — framework-specific span naming (especially Go's manual
instrumentation and Rust's OTLP ingestion) may require adjusting the metric
names or adding `resource_name`/`operation_name` tag filters.
