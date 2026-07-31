# 0004: Force 100% trace sampling and dual-format propagation extraction

## Status
Accepted

## Context
Standardizing purely on W3C tracecontext (to match Rust's OTel default)
would drop Datadog's own `dd=` sampling-priority segment on any hop that
passes through the Rust service, since Rust's OTel exporter doesn't emit
it. Combined with Datadog's default adaptive sampler, that risks partial
or dropped traces crossing the star graph — acceptable in a real
production system, actively confusing in a demo meant to show a complete
request path.

## Decision
- Set extraction to `tracecontext,datadog` on all 4 dd-trace stacks, so
  Datadog-native headers are still honored if present, while tracecontext
  remains the common wire format.
- Force 100% sampling everywhere: `DD_TRACE_SAMPLE_RATE=1` on the dd-trace
  stacks, `AlwaysOn` sampler in Rust's OTel setup.

## Consequences
- Every request produces a complete trace across all apps in the star
  graph — no debugging "why is this trace missing 2 spans."
  cost of ignoring sampling is fine at this scale.
- This configuration is explicitly wrong for a real production org (100%
  sampling doesn't scale) — anyone reusing this compose stack as a
  template for a real service must revisit this file first.
