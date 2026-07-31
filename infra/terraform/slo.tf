# Two grouped SLOs, not 20 individual ones — see docs/adr/0003.
#
# NOTE: these queries assume Datadog's generic top-level APM span metrics
# (trace.http.request.hits/.errors/.duration), which is the closest
# framework-agnostic metric family shared across dd-trace's auto-instrumented
# stacks (Node/Python/Java), dd-trace-go's manually wrapped handlers, and
# Rust's OTLP-ingested spans (once DD_OTLP_CONFIG_TRACES_SPAN_NAME_AS_RESOURCE_NAME
# is set, per the Agent config in docker-compose.yml). Verify these metric
# names in Datadog's Metrics Explorer against real traffic (task: "bring up
# stack and verify end-to-end") and adjust the queries below if the actual
# ingested metric names differ per stack.

resource "datadog_monitor" "success_rate_by_service" {
  name    = "[org-wide-sim] success rate by service"
  type    = "query alert"
  message = "Read-only monitor backing the success-rate SLO. No notification target by design."

  query = "sum(last_5m):sum:trace.http.request.errors{env:${var.env}} by {service}.as_count() / sum:trace.http.request.hits{env:${var.env}} by {service}.as_count() > 0.01"

  monitor_thresholds {
    critical = 0.01
  }

  notify_no_data    = false
  renotify_interval = 0
  tags              = ["project:org-wide-telemetry-dashboard", "purpose:slo"]
}

resource "datadog_monitor" "p95_latency_by_service" {
  name    = "[org-wide-sim] p95 latency by service"
  type    = "query alert"
  message = "Read-only monitor backing the p95-latency SLO. No notification target by design."

  query = "avg(last_5m):p95:trace.http.request.duration{env:${var.env}} by {service} > 0.5"

  monitor_thresholds {
    critical = 0.5
  }

  notify_no_data    = false
  renotify_interval = 0
  tags              = ["project:org-wide-telemetry-dashboard", "purpose:slo"]
}

resource "datadog_service_level_objective" "success_rate" {
  name        = "Org-wide success rate (99%)"
  type        = "monitor"
  description = "Grouped by service - one SLO object, independent budget per app. See docs/adr/0003."
  monitor_ids = [datadog_monitor.success_rate_by_service.id]

  thresholds {
    timeframe = "30d"
    target    = 99
    warning   = 99.5
  }

  tags = ["project:org-wide-telemetry-dashboard"]
}

resource "datadog_service_level_objective" "p95_latency" {
  name        = "Org-wide p95 latency (<500ms)"
  type        = "monitor"
  description = "Grouped by service - one SLO object, independent budget per app. See docs/adr/0003."
  monitor_ids = [datadog_monitor.p95_latency_by_service.id]

  thresholds {
    timeframe = "30d"
    target    = 99
    warning   = 99.5
  }

  tags = ["project:org-wide-telemetry-dashboard"]
}
