# 0003: Two metric-based SLOs grouped by service, not one SLO per app

## Status
Accepted

## Context
The original intent was "one uniform SLO reused across all 10 apps." That
phrasing doesn't map onto a real Datadog object: an SLO has exactly one
SLI, so success-rate and p95-latency are necessarily two separate SLOs,
not one. The remaining question was whether to instantiate that pair once
per app (20 SLO objects) or once total using a grouped query.

## Decision
Define exactly 2 metric-based SLOs in Terraform — one for success-rate
(99%), one for p95-latency (<500ms) — each using a query grouped `by
{service}`. Datadog computes an independent budget per service from each
grouped SLO, so the status grid's per-row health still reflects each
app individually, without 20 near-identical Terraform resources.

## Consequences
- Adding/removing an app requires no new SLO resource — it's picked up
  automatically by the grouped query as soon as it emits the tagged
  metric.
- All 10 apps are held to literally the same threshold; per-app tuning
  (e.g. a worker that's allowed higher latency than the gateway) is not
  supported by this structure and would require reverting to individual
  SLOs later.
- The dashboard's "SLO budget remaining" KPI needs to decide whether it
  shows an org-wide rollup or a specific service's budget — resolved
  separately as an org-wide aggregate in the dashboard design.
