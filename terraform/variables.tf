variable "region" {
  type    = string
  default = "ap-southeast-2"
}

variable "project" {
  description = "Name prefix and Project tag on every resource"
  type        = string
  default     = "capstone"
}

variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "public_subnet_cidr" {
  type    = string
  default = "10.20.1.0/24"
}

variable "instance_type" {
  description = "Needs about 8 GB for Jenkins + SonarQube + k3s + monitoring; m7i-flex.large is free-plan eligible"
  type        = string
  default     = "m7i-flex.large"
}

variable "root_volume_gb" {
  type    = number
  default = 30
}

variable "my_ip_cidr" {
  description = "Your public IP as x.x.x.x/32; admin ports are open only to this address"
  type        = string
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/capstone.pub"
}

variable "admin_ports" {
  description = "Ports open only to my_ip_cidr"
  type        = map(number)
  default = {
    ssh        = 22
    app_http   = 80
    grafana    = 3000
    jenkins    = 8080
    sonarqube  = 9000
    prometheus = 9090
  }
}

variable "ecr_repo_name" {
  type    = string
  default = "taskboard"
}
