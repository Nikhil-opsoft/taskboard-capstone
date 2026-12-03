#!/usr/bin/env bash
# Writes ansible/inventory.ini from the Terraform output, so the server IP is never typed by hand
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
ip="$(terraform -chdir="$root/terraform" output -raw public_ip)"
cat > "$root/ansible/inventory.ini" <<INV
[capstone]
host ansible_host=$ip ansible_user=ubuntu ansible_ssh_private_key_file=~/.ssh/capstone
INV
echo "inventory: host -> $ip"
