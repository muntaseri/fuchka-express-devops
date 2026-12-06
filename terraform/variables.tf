variable "aws_region" {
  description = "AWS region for the Eid Rush lab instance."
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "GitHub username applied to the Owner resource tag."
  type        = string
  default     = "muntaseri"
}

variable "name_prefix" {
  description = "Prefix used for AWS resource names."
  type        = string
  default     = "fuchka"
}

variable "instance_type" {
  description = "Small instance type; check current account and region free-tier eligibility."
  type        = string
  default     = "t3.micro"
}

variable "zabbix_server" {
  description = "Reachable DNS name or IP address for the Zabbix server active-check endpoint."
  type        = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9.-]*(:[0-9]+)?$", trimspace(var.zabbix_server)))
    error_message = "Set zabbix_server to a DNS name or IPv4 address with an optional port."
  }
}

variable "admin_cidr" {
  description = "Optional single operator CIDR for SSH access (for example 203.0.113.4/32). Null disables SSH ingress."
  type        = string
  default     = null

  validation {
    condition     = var.admin_cidr == null ? true : (trimspace(var.admin_cidr) == "" ? true : can(cidrhost(var.admin_cidr, 0)))
    error_message = "admin_cidr must be a valid CIDR, empty, or null."
  }
}
