variable "api_url" {
  type = string
  validation {
    condition     = can(regex("^https://.+/api2/json$", var.api_url))
    error_message = "Use an HTTPS Proxmox API endpoint ending in /api2/json."
  }
}

variable "node" {
  type = string
}

variable "template_id" {
  type = number
}

variable "template_name" {
  type = string
}

variable "bridge" {
  type = string
}

variable "vm_storage" {
  type = string
}

variable "iso_storage" {
  type = string
}

variable "cores" {
  type = number
}

variable "memory" {
  type = number
}

variable "disk_size" {
  type = string
}

variable "iso_url" {
  type = string
}

variable "iso_sha512" {
  type = string
  validation {
    condition     = can(regex("^[0-9a-f]{128}$", var.iso_sha512))
    error_message = "Supply the Debian SHA512 digest in lowercase hex."
  }
}

variable "build_key" {
  type = string
}

variable "http_bind_address" {
  type = string
}
