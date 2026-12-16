variable "env" {
  description = "The DD_ENV tag value used by all 10 apps + loadgen."
  type        = string
  default     = "simulated-org"
}

variable "services" {
  description = "The 10 app service names, matching each container's DD_SERVICE tag."
  type        = list(string)
  default = [
    "node-service", "node-worker",
    "python-service", "python-worker",
    "go-service", "go-worker",
    "rust-service", "rust-worker",
    "java-service", "java-worker",
  ]
}
