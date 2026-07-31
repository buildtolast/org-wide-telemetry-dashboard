# Layout locked in during the grilling session: KPI row -> 10-row status
# grid (one table widget grouped by service, not 10 hand-placed widgets,
# per Opus review) -> service map. See CONTEXT.md for widget definitions.
#
# Queries sum across all 6 per-stack trace metric families (see slo.tf) -
# verified against the real running stack, not the originally-assumed
# single "trace.http.request" family.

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
            q          = "(${local.hits_query} - ${local.errors_query}) / (${local.hits_query})"
            aggregator = "avg"
          }
        }
      }

      widget {
        service_level_objective_definition {
          title        = "Success-rate SLO budget remaining"
          view_type    = "detail"
          view_mode    = "overall"
          slo_id       = datadog_service_level_objective.success_rate.id
          time_windows = ["30d"]
        }
      }

      widget {
        query_value_definition {
          title = "Req/s (all apps)"
          request {
            q          = replace(local.hits_query, ".as_count()", ".as_rate()")
            aggregator = "avg"
          }
        }
      }

      widget {
        query_value_definition {
          title = "Overall p95 latency"
          request {
            q          = local.latency_query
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
        q     = replace(local.hits_query, ".as_count()", ".as_rate()")
        alias = "req/s"
      }

      request {
        q     = "(${local.errors_query}) / (${local.hits_query}) * 100"
        alias = "error %"
      }

      request {
        q     = local.latency_query
        alias = "p95 latency"
      }
    }
  }

  widget {
    servicemap_definition {
      title   = "Service map"
      service = "node-service"
      filters = ["env:${var.env}"]
    }
  }

  widget {
    log_stream_definition {
      title                 = "Log stream"
      query                 = "env:${var.env}"
      show_date_column      = true
      show_message_column   = true
      message_display       = "expanded-md"
      columns               = ["core_host", "core_service", "core_status"]

      sort {
        column = "time"
        order  = "desc"
      }
    }
  }
}
