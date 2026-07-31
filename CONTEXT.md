# Context: OrgWideTelemetryDashboard

A local simulation of an org-wide engineering estate: 10 small toy HTTP
services across 5 language stacks, all reporting into one Datadog dashboard
that reads as a single "org health" view.

## Glossary

**App**
A single deployable toy service. There are 10: one `{stack}-service` and one
`{stack}-worker` per stack, for stack in {node, python, go, rust, java}.

**Stack**
One of the 5 language/runtime combinations an app pair is built in: Node.js,
Python, Go, Rust, Java. Each stack owns exactly one `-service` and one
`-worker`.

**Service app** (`{stack}-service`)
The stack's app that participates in the request graph. `node-service` is
the one entry point that receives calls from Loadgen and fans out to the
other 4 stacks' service apps. The other 4 service apps (`python-service`,
`go-service`, `rust-service`, `java-service`) receive calls from
`node-service` and do not call further.

**Worker app** (`{stack}-worker`)
The stack's app that does NOT participate in the request graph. Each
worker is triggered directly by Loadgen on its own interval (not by
`node-service`), does its unit of work, and returns — it never calls
another app.

**Loadgen**
A dedicated, Datadog-instrumented container that continuously generates
traffic: it calls `node-service` on one interval, and each of the 5
`-worker` apps on their own (separate) intervals. It is the root node of
every trace and the root node of the service map — this is deliberate, so
the map has no orphan nodes and no app claims to be "standalone" while
still receiving inbound calls from something.

**Chaos window**
A per-app fault-injection state machine, not a flat error rate. Each app
runs at a low baseline (~0.2-0.5% error rate, latency mostly under the SLO
threshold) and, on a random per-app schedule, enters a short (60-90s)
burst window with elevated error rate and latency. Outside burst windows,
apps run within the org's SLO; a flat elevated rate was rejected because
it would burn the SLO's error budget permanently instead of producing
organic-looking incidents.

**SLO**
The org-wide reliability target, defined once per SLI (not once per app):
one metric-based SLO for success-rate (99%) grouped `by {service}`, and
one metric-based SLO for p95 latency (<500ms) grouped `by {service}`. Each
app's row in the status grid reads its health off these two shared
definitions, not a bespoke per-app threshold.

**Org health**
The dashboard's single top-line number: the aggregate proportion of the 10
service+worker apps currently within both SLOs. Distinct from either
individual SLO's error budget, which is tracked as its own KPI.

**Service map**
The dashboard widget rendering Datadog APM's detected dependency graph.
Given Loadgen's instrumentation, it should render as: Loadgen → node-service
→ {python,go,rust,java}-service, and Loadgen → each of the 5 `-worker` apps.

## Environment

- All 10 apps + Loadgen + Datadog Agent run as containers in one
  docker-compose stack, on one machine — a local simulation, not a
  production multi-account org.
- Trace propagation: W3C tracecontext for injection, dual extraction
  (`tracecontext,datadog`) so Datadog's `dd=` sampling-priority segment
  survives round-trips through Rust's OTel exporter. Sampling is forced to
  100% everywhere (`DD_TRACE_SAMPLE_RATE=1` / OTel AlwaysOn) — this is a
  low-traffic demo where every trace should be complete, not a
  representative production sample.
- Rust has no official dd-trace auto-instrumentation; it uses manual
  OpenTelemetry (`tracing` crate + OTLP exporter) against the Datadog
  Agent's OTLP intake instead.
- Dashboard and SLOs are defined as code via Terraform, not built by hand
  in the Datadog UI.
