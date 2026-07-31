# Two grouped SLOs, not 20 individual ones — see docs/adr/0003.
#
# Verified against real traffic from the running compose stack (see task:
# "bring up stack and verify end-to-end"): each stack's spans normalize
# under a DIFFERENT top-level APM metric family, not one shared
# "trace.http.request" family as originally assumed. Confirmed via
# Datadog's metrics query API:
#   Node (node-service, node-worker)   -> trace.express.request.*
#   Python (python-service/-worker)    -> trace.fastapi.request.*
#   Java (java-service/-worker)        -> trace.servlet.request.*
#   Go (go-service, go-worker)         -> trace.http.request.*
#   Rust rust-service                  -> trace.work.* (span named "work")
#   Rust rust-worker                   -> trace.run.* (span named "run")
# Each service's data appears in exactly one of these six families, so
# summing all six (grouped by {service}) in one query merges cleanly into
# a single per-service breakdown without double-counting.

locals {
  trace_metric_families = [
    "trace.express.request", # Node
    "trace.fastapi.request", # Python
    "trace.servlet.request", # Java
    "trace.http.request",    # Go
    "trace.work",            # Rust rust-service
    "trace.run",             # Rust rust-worker
  ]

  hits_query    = join(" + ", [for m in local.trace_metric_families : "sum:${m}.hits{env:${var.env}} by {service}.as_count()"])
  errors_query  = join(" + ", [for m in local.trace_metric_families : "sum:${m}.errors{env:${var.env}} by {service}.as_count()"])
  latency_query = join(" + ", [for m in local.trace_metric_families : "p95:${m}{env:${var.env}} by {service}"])
}

resource "datadog_monitor" "success_rate_by_service" {
  name    = "[org-wide-sim] success rate by service"
  type    = "query alert"
  message = "Read-only monitor backing the success-rate SLO. No notification target by design."

  query = "sum(last_5m):(${local.errors_query}) / (${local.hits_query}) > 0.01"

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

  query = "avg(last_5m):(${local.latency_query}) > 0.5"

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
