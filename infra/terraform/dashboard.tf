# Layout locked in during the grilling session: KPI row -> 10-row status
# grid (one table widget grouped by service, not 10 hand-placed widgets,
# per Opus review) -> service map -> log stream. See CONTEXT.md for widget
# definitions.
#
# Queries sum across all 6 per-stack trace metric families (see slo.tf) -
# verified against the real running stack, not the originally-assumed
# single "trace.http.request" family.

resource "datadog_dashboard" "org_wide_status" {
  title       = "Org-wide status"
  description = "Simulated org-wide health across the 10-app, 5-stack demo estate."
  layout_type = "ordered"

  widget {
    note_definition {
      content          = "**Org-wide status** - simulated health across 10 apps, 5 language stacks.\n\nHealth is driven by 2 shared SLOs: success rate >= 99%, p95 latency < 500ms (docs/adr/0003). Fault injection runs low-baseline with periodic burst windows per app (docs/adr/0002), so occasional yellow/red rows are expected, not a bug."
      background_color = "gray"
      font_size        = "14"
      text_align       = "left"
      show_tick        = false
    }
  }

  widget {
    group_definition {
      title       = "KPI row"
      layout_type = "ordered"

      widget {
        query_value_definition {
          title      = "Org health"
          precision  = 1
          autoscale  = false
          custom_unit = "%"
          request {
            q          = "(${local.hits_query} - ${local.errors_query}) / (${local.hits_query}) * 100"
            aggregator = "avg"
            conditional_formats {
              comparator      = "<"
              value           = "95"
              palette         = "white_on_red"
            }
            conditional_formats {
              comparator      = "<"
              value           = "99"
              palette         = "white_on_yellow"
            }
            conditional_formats {
              comparator      = ">="
              value           = "99"
              palette         = "white_on_green"
            }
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
          title       = "Req/s (all apps)"
          precision   = 1
          custom_unit = "req/s"
          request {
            q          = replace(local.hits_query, ".as_count()", ".as_rate()")
            aggregator = "avg"
          }
        }
      }

      widget {
        query_value_definition {
          title       = "Overall p95 latency"
          precision   = 0
          custom_unit = "ms"
          request {
            q          = "(${local.latency_query}) * 1000"
            aggregator = "avg"
            conditional_formats {
              comparator = ">"
              value      = "500"
              palette    = "white_on_red"
            }
            conditional_formats {
              comparator = "<="
              value      = "500"
              palette    = "white_on_green"
            }
          }
        }
      }
    }
  }

  widget {
    query_table_definition {
      title          = "Service status grid"
      has_search_bar = "auto"

      # One row per service (grouped by the {service} tag), one column per
      # request below - req/s, error %, p95 - matching the grid mockup.
      request {
        q     = replace(local.hits_query, ".as_count()", ".as_rate()")
        alias = "req/s"
        order = "desc"
      }

      request {
        q     = "(${local.errors_query}) / (${local.hits_query}) * 100"
        alias = "error %"

        conditional_formats {
          comparator = ">"
          value      = "5"
          palette    = "white_on_red"
        }
        conditional_formats {
          comparator = ">"
          value      = "1"
          palette    = "white_on_yellow"
        }
        conditional_formats {
          comparator = "<="
          value      = "1"
          palette    = "white_on_green"
        }
      }

      request {
        q     = "(${local.latency_query}) * 1000"
        alias = "p95 latency (ms)"

        conditional_formats {
          comparator = ">"
          value      = "500"
          palette    = "white_on_red"
        }
        conditional_formats {
          comparator = "<="
          value      = "500"
          palette    = "white_on_green"
        }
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
      title               = "Log stream"
      query               = "env:${var.env}"
      show_date_column    = true
      show_message_column = true
      message_display     = "expanded-md"
      columns             = ["core_host", "core_service", "core_status"]

      sort {
        column = "time"
        order  = "desc"
      }
    }
  }
}
