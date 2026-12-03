#!/usr/bin/env bash
# Rebuilds the whole environment from the repository: AWS (Terraform) -> host configuration (Ansible).
# Jenkins then indexes the repository on its first start and runs the pipeline for main,
# which builds, scans, pushes and deploys the application. No manual steps.
#
# Prerequisites (one-time, see docs/README.md): aws login, the Terraform state bucket,
# ~/.capstone-secrets/github_token, and the SSH key ~/.ssh/capstone loaded in ssh-agent.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
start=$(date +%s)

echo "==> 1/4  Your public IP (admin ports are opened only to it)"
echo "my_ip_cidr = \"$(curl -4 -s https://checkip.amazonaws.com)/32\"" > "$root/terraform/terraform.tfvars"
cat "$root/terraform/terraform.tfvars"

echo "==> 2/4  Terraform: VPC, security group, IAM, EC2, S3, ECR"
terraform -chdir="$root/terraform" init -input=false -backend-config=backend.hcl > /dev/null
terraform -chdir="$root/terraform" apply -input=false -auto-approve

echo "==> 3/4  Ansible inventory from the Terraform output, then wait for SSH"
"$root/scripts/make-inventory.sh"
ip="$(terraform -chdir="$root/terraform" output -raw public_ip)"
ssh-keygen -R "$ip" > /dev/null 2>&1 || true          # a rebuilt host has a new SSH host key
until ssh -i ~/.ssh/capstone -o StrictHostKeyChecking=accept-new -o ConnectTimeout=5 "ubuntu@$ip" true 2>/dev/null; do
  echo "    waiting for the instance to accept SSH..."; sleep 10
done

echo "==> 4/4  Ansible: hardening, Docker, SonarQube, k3s, Jenkins, monitoring"
cd "$root/ansible"
ansible-playbook site.yml

echo
echo "Done in $(( ($(date +%s) - start) / 60 )) min. Jenkins now indexes the repository and deploys main by itself."
echo "  Jenkins:    http://$ip:8080/job/taskboard/"
echo "  App:        http://$ip/api/info   (available once the main pipeline has deployed)"
echo "  Grafana:    http://$ip:3000"
echo "  Prometheus: http://$ip:9090"
