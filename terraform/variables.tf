variable "name" {
  description = "Prefix used to name every resource."
  type        = string
  default     = "assas-tf"
}

variable "vm_location" {
  description = "Azure region of the target VM."
  type        = string
  default     = "spaincentral"
}

variable "sentinel_location" {
  description = "Azure region of the workspace and the data collection rule. Sentinel must be available there."
  type        = string
  default     = "germanywestcentral"
}

variable "vm_size" {
  description = "Size of the target VM."
  type        = string
  default     = "Standard_B2ats_v2"
}

variable "admin_username" {
  description = "Admin user created on the VM."
  type        = string
  default     = "assas-user"
}

variable "ssh_public_key_path" {
  description = "Path to the SSH public key allowed to log in."
  type        = string
  default     = "~/.ssh/soc_lab.pub"
}

variable "my_ip" {
  description = "Your public IPv4 address, without /32. Only this address can reach port 22."
  type        = string
  sensitive   = true

  validation {
    condition     = can(cidrhost("${var.my_ip}/32", 0)) && !startswith(var.my_ip, "0.")
    error_message = "my_ip must be a single IPv4 address, for example 203.0.113.10."
  }
}
