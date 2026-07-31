# Custom span-based metrics, replacing the fragile approach of summing 6
# different per-stack APM metric families (trace.express.request.*,
# trace.fastapi.request.*, trace.servlet.request.*, trace.http.request.*,
# trace.work.*, trace.run.*).
#
# Root cause: Datadog's auto-generated APM trace metrics only carry a fixed
# default tag set (service/env/version/resource) - custom span tags like
# our `stack` tag (set via DD_TAGS/DD_STACK) do NOT propagate into those
# rollups. datadog_spans_metric defines a custom metric computed directly
# from spans, with our own group_by tags, unifying all 5 stacks under one
# metric name instead of 6.

resource "datadog_spans_metric" "org_wide_hits" {
  name = "org_wide.request.hits"

  filter {
    query = "env:${var.env} @_top_level:1"
  }

  group_by {
    path     = "service"
    tag_name = "service"
  }

  group_by {
    path     = "@stack"
    tag_name = "stack"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }

  compute {
    aggregation_type = "count"
  }
}

resource "datadog_spans_metric" "org_wide_errors" {
  name = "org_wide.request.errors"

  filter {
    query = "env:${var.env} @_top_level:1 status:error"
  }

  group_by {
    path     = "service"
    tag_name = "service"
  }

  group_by {
    path     = "@stack"
    tag_name = "stack"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }

  compute {
    aggregation_type = "count"
  }
}

resource "datadog_spans_metric" "org_wide_duration" {
  name = "org_wide.request.duration"

  filter {
    query = "env:${var.env} @_top_level:1"
  }

  group_by {
    path     = "service"
    tag_name = "service"
  }

  group_by {
    path     = "@stack"
    tag_name = "stack"
  }

  group_by {
    path     = "env"
    tag_name = "env"
  }

  compute {
    aggregation_type   = "distribution"
    path               = "@duration"
    include_percentiles = true
  }
}
