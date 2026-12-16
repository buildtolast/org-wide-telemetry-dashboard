terraform {
  required_providers {
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.45"
    }
  }
}

# The Datadog provider reads DD_API_KEY / DD_APP_KEY / DD_SITE from the
# environment automatically, so no explicit api_key/app_key here — export
# them before running terraform (see .env.example at the repo root).
provider "datadog" {}
