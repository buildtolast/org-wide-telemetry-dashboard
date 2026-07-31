# Layout locked in during the grilling session: KPI row -> 10-row status
# grid (one table widget grouped by service, not 10 hand-placed widgets,
# per Opus review) -> service map. See CONTEXT.md for widget definitions.

resource "datadog_dashboard" "org_wide_status" {
  title       = "Org-wide status"
  description = "Simulated org-wide health across the 10-app, 5-stack demo estate."
  layout_type = "ordered"

  widget {
    group_definition {
      title       = "KPI row"
      layout_type = "ordered"

      widget {
        query_value_definition {
          title = "Org health"
          request {
            q          = "sum:trace.http.request.hits{env:${var.env}}.as_count()"
            aggregator = "avg"
          }
        }
      }

      widget {
        slo_definition {
          title    = "Success-rate SLO budget remaining"
          view_type = "detail"
          slo_id   = datadog_service_level_objective.success_rate.id
          time_windows = ["30d"]
        }
      }

      widget {
        query_value_definition {
          title = "Req/s (all apps)"
          request {
            q          = "sum:trace.http.request.hits{env:${var.env}}.as_rate()"
            aggregator = "avg"
          }
        }
      }

      widget {
        query_value_definition {
          title = "Overall p95 latency"
          request {
            q          = "p95:trace.http.request.duration{env:${var.env}}"
            aggregator = "avg"
          }
        }
      }
    }
  }

  widget {
    query_table_definition {
      title = "Service status grid"

      # One row per service (grouped by the {service} tag), one column per
      # request below - req/s, error %, p95 - matching the grid mockup.
      request {
        q     = "sum:trace.http.request.hits{env:${var.env}} by {service}.as_rate()"
        alias = "req/s"
      }

      request {
        q     = "(sum:trace.http.request.errors{env:${var.env}} by {service}.as_count() / sum:trace.http.request.hits{env:${var.env}} by {service}.as_count()) * 100"
        alias = "error %"
      }

      request {
        q     = "p95:trace.http.request.duration{env:${var.env}} by {service}"
        alias = "p95 latency"
      }
    }
  }

  widget {
    servicemap_definition {
      title    = "Service map"
      service  = "node-service"
      filters  = ["env:${var.env}"]
    }
  }
}
