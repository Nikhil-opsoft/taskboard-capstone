# GitHub publishes the IP ranges its webhooks come from; only those may reach Jenkins' webhook port
data "http" "github_meta" {
  url             = "https://api.github.com/meta"
  request_headers = { Accept = "application/json" }
}

locals {
  github_hook_cidrs = [for c in jsondecode(data.http.github_meta.response_body).hooks : c if !strcontains(c, ":")]
}

resource "aws_security_group" "host" {
  name        = "${var.project}-host-sg"
  description = "Admin ports from my IP only; Jenkins webhook from GitHub only"
  vpc_id      = aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "admin_from_me" {
  for_each          = var.admin_ports
  security_group_id = aws_security_group.host.id
  description       = "${each.key} from my IP"
  cidr_ipv4         = var.my_ip_cidr
  ip_protocol       = "tcp"
  from_port         = each.value
  to_port           = each.value
}

resource "aws_vpc_security_group_ingress_rule" "github_webhook" {
  for_each          = toset(local.github_hook_cidrs)
  security_group_id = aws_security_group.host.id
  description       = "GitHub webhook to Jenkins"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = var.admin_ports["jenkins"]
  to_port           = var.admin_ports["jenkins"]
}

resource "aws_vpc_security_group_egress_rule" "all_out" {
  security_group_id = aws_security_group.host.id
  description       = "Outbound for packages, images, GitHub"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
