# 0001: Loadgen is an instrumented app, not an external test harness

## Status
Accepted

## Context
The original design had 5 "standalone" worker apps with no inbound callers,
alongside a load generator that pings them. That's a direct contradiction —
either they're standalone or something calls them — and it would have made
the service-map widget show 5 orphaned nodes, since Datadog's service map
only draws edges it observes in APM traces.

## Decision
Loadgen is built as a real (small) instrumented service, tagged and traced
like any other app, and is the thing that calls `node-service` and each of
the 5 `-worker` apps. It is the root of the service map and the root of
every trace.

## Consequences
- The service map is honest: every node has a caller, nothing is an
  unexplained island.
- Loadgen needs the same tagging/instrumentation discipline as the 10 real
  apps (env/service/version tags, trace propagation config) — it is not a
  throwaway curl loop.
- "Standalone worker" now means "not part of the request graph between
  business apps," not "receives no traffic at all." Recorded in
  CONTEXT.md to avoid re-litigating the term.
