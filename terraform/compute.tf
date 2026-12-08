# Latest Ubuntu 24.04 LTS, looked up from Canonical's public parameter (no hard-coded AMI ID)
data "aws_ssm_parameter" "ubuntu" {
  name = "/aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id"
}

resource "aws_key_pair" "admin" {
  key_name   = "${var.project}-admin"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

resource "aws_instance" "host" {
  ami                    = data.aws_ssm_parameter.ubuntu.insecure_value
  instance_type          = var.instance_type
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.host.id]
  iam_instance_profile   = aws_iam_instance_profile.host.name
  key_name               = aws_key_pair.admin.key_name

  metadata_options {
    http_tokens                 = "required" # IMDSv2 only
    http_put_response_hop_limit = 2          # lets containers on the host reach the instance role
  }

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_gb
    encrypted   = true
  }

  tags = { Name = "${var.project}-host" }

  # Canonical publishes a new Ubuntu image every few weeks. Without this, every new image would make Terraform
  # replace (delete and recreate) the running server. A rebuild from scratch still picks up the latest image;
  # the running server is patched in place by apt instead.
  lifecycle {
    ignore_changes = [ami]
  }
}

# Fixed public IP: survives stop/start, so the webhook and URLs do not change
resource "aws_eip" "host" {
  domain     = "vpc"
  instance   = aws_instance.host.id
  depends_on = [aws_internet_gateway.main]
  tags       = { Name = "${var.project}-eip" }
}
