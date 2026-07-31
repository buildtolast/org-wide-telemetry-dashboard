# Rebuilt to match the dark-theme mockup shared during the session
# (dashboard-mockup.html): template variables up top, a native monitor
# status overview (which bundles the mockup's separate counts + list into
# one Datadog widget), an SLO summary list, error-rate/latency toplists,
# and a request-volume timeseries — laid out with layout_type = "free" so
# widgets sit side-by-side like the mockup's 12-column CSS grid, instead
# of the "ordered" layout's forced full-width stacking.
#
# Uses the same custom span-based metrics as slo.tf (org_wide.request.*,
# see spans_metrics.tf) so $stack actually filters correctly - APM's
# auto-generated trace metrics don't carry custom tags like `stack`.
# $env / $service / $stack are dashboard template variables (substituted
# live in the UI); monitors in slo.tf can't use them and stay on var.env.

locals {
  dash_hits_query    = "sum:org_wide.request.hits{env:$env,service:$service,stack:$stack} by {service}.as_count()"
  dash_errors_query  = "sum:org_wide.request.errors{env:$env,service:$service,stack:$stack} by {service}.as_count()"
  dash_latency_query = "p95:org_wide.request.duration{env:$env,service:$service,stack:$stack} by {service}"
}

resource "datadog_dashboard" "org_wide_status" {
  title       = "Org-wide status"
  description = "Simulated org-wide health across the 10-app, 5-stack demo estate."
  layout_type = "free"

  depends_on = [
    datadog_spans_metric.org_wide_hits,
    datadog_spans_metric.org_wide_errors,
    datadog_spans_metric.org_wide_duration,
  ]

  template_variable {
    name     = "env"
    prefix   = "env"
    defaults = [var.env]
  }

  template_variable {
    name     = "service"
    prefix   = "service"
    defaults = ["*"]
  }

  template_variable {
    name     = "stack"
    prefix   = "stack"
    defaults = ["*"]
  }

  widget {
    note_definition {
      content           = "**Org-wide status** - simulated health across 10 apps, 5 language stacks.\n\nHealth is driven by 2 shared SLOs: success rate >= 99%, p95 latency < 500ms (docs/adr/0003). Fault injection runs low-baseline with periodic burst windows per app (docs/adr/0002), so occasional yellow/red rows are expected, not a bug. Use the env/service/stack variables above to filter the whole view."
      background_color  = "gray"
      font_size          = "14"
      text_align         = "left"
      show_tick          = false
    }
    widget_layout {
      x      = 0
      y      = 0
      width  = 96
      height = 8
    }
  }

  widget {
    manage_status_definition {
      title            = "Monitor status overview"
      query            = "tag:(\"project:org-wide-telemetry-dashboard\")"
      summary_type     = "monitors"
      display_format   = "countsAndList"
      color_preference = "text"
      sort             = "status,asc"
      hide_zero_counts = true
    }
    widget_layout {
      x      = 0
      y      = 9
      width  = 96
      height = 30
    }
  }

  widget {
    query_value_definition {
      title       = "Org health"
      precision   = 1
      autoscale   = false
      custom_unit = "%"
      request {
        q          = "(${local.dash_hits_query} - ${local.dash_errors_query}) / (${local.dash_hits_query}) * 100"
        aggregator = "avg"
        conditional_formats {
          comparator = "<"
          value      = "95"
          palette    = "white_on_red"
        }
        conditional_formats {
          comparator = "<"
          value      = "99"
          palette    = "white_on_yellow"
        }
        conditional_formats {
          comparator = ">="
          value      = "99"
          palette    = "white_on_green"
        }
      }
    }
    widget_layout {
      x      = 0
      y      = 40
      width  = 32
      height = 20
    }
  }

  widget {
    slo_list_definition {
      title = "SLO status summary"
      request {
        request_type = "slo_list"
        query {
          query_string = "tag:(\"project:org-wide-telemetry-dashboard\")"
          limit        = 20
        }
      }
    }
    widget_layout {
      x      = 33
      y      = 40
      width  = 63
      height = 20
    }
  }

  widget {
    toplist_definition {
      title = "Error rate by service (top offenders)"
      request {
        q = "(${local.dash_errors_query}) / (${local.dash_hits_query}) * 100"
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
        style {
          palette = "datadog16"
        }
      }
    }
    widget_layout {
      x      = 0
      y      = 61
      width  = 47
      height = 25
    }
  }

  widget {
    toplist_definition {
      title = "p95 latency by service"
      request {
        q = "(${local.dash_latency_query}) * 1000"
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
        style {
          palette = "datadog16"
        }
      }
    }
    widget_layout {
      x      = 49
      y      = 61
      width  = 47
      height = 25
    }
  }

  widget {
    timeseries_definition {
      title       = "Request volume by service"
      show_legend = true
      legend_size = "auto"
      request {
        q            = replace(local.dash_hits_query, ".as_count()", ".as_rate()")
        display_type = "line"
      }
    }
    widget_layout {
      x      = 0
      y      = 87
      width  = 96
      height = 25
    }
  }

  widget {
    servicemap_definition {
      title   = "Service map"
      service = "node-service"
      filters = ["env:$env"]
    }
    widget_layout {
      x      = 0
      y      = 113
      width  = 96
      height = 30
    }
  }

  widget {
    log_stream_definition {
      title               = "Log stream"
      query               = "env:$env service:$service"
      show_date_column    = true
      show_message_column = true
      message_display     = "expanded-md"
      columns             = ["core_host", "core_service", "core_status"]

      sort {
        column = "time"
        order  = "desc"
      }
    }
    widget_layout {
      x      = 0
      y      = 144
      width  = 96
      height = 30
    }
  }
}
