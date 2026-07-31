# 0002: Fault injection uses burst windows, not a flat elevated rate

## Status
Accepted

## Context
The goal was a dashboard with organic-looking red/yellow noise without
manual intervention. The first design was "always-on random chaos": a
fixed error/latency injection probability from process start. But against
a 99% success-rate / p95<500ms SLO, any flat rate above ~1% permanently
burns the error budget — the dashboard would show every app as
perpetually degraded rather than occasionally, which defeats the purpose
of having an SLO at all.

## Decision
Each app runs a per-app chaos state machine: a low baseline (~0.2-0.5%
error rate, latency mostly under 500ms) most of the time, with a randomly
scheduled 60-90s "burst window" where error rate and latency spike. Outside
burst windows the app is comfortably within SLO.

## Consequences
- The SLO's error budget behaves meaningfully — it drains during bursts
  and recovers between them, instead of monotonically draining to zero.
- Burst scheduling needs to be randomized per-app (not synchronized) or
  every app will appear to fail simultaneously, which looks scripted
  rather than organic.
- Slightly more implementation than a flat probability check, but it's
  the difference between the SLO being decorative and the SLO being real.
