# Two grouped SLOs, not 20 individual ones — see docs/adr/0003.
#
# Uses the custom span-based metrics defined in spans_metrics.tf
# (org_wide.request.hits/.errors/.duration), which unify all 5 stacks
# under one metric name with real service+stack grouping - replacing an
# earlier approach that summed 6 different per-stack APM metric families
# (trace.express.request.*, trace.fastapi.request.*, etc.), which worked
# but couldn't carry the custom `stack` tag (APM's auto-generated trace
# metrics only support a fixed default tag set).

locals {
  hits_query    = "sum:org_wide.request.hits{env:${var.env}} by {service}.as_count()"
  errors_query  = "sum:org_wide.request.errors{env:${var.env}} by {service}.as_count()"
  latency_query = "p95:org_wide.request.duration{env:${var.env}} by {service}"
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

  depends_on = [
    datadog_spans_metric.org_wide_hits,
    datadog_spans_metric.org_wide_errors,
  ]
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

  depends_on = [datadog_spans_metric.org_wide_duration]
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
