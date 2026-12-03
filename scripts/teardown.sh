#!/usr/bin/env bash
# Destroys every AWS resource of the environment and checks that nothing tagged Project=capstone is left.
# The Terraform state bucket is NOT destroyed: it lives outside this configuration on purpose.
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
region=ap-southeast-2

terraform -chdir="$root/terraform" init -input=false -backend-config=backend.hcl > /dev/null
terraform -chdir="$root/terraform" destroy -input=false -auto-approve

echo "==> Leftover check: resources still tagged Project=capstone (expected: only the state bucket)"
aws resourcegroupstaggingapi get-resources --region "$region" \
  --tag-filters Key=Project,Values=capstone \
  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n'
echo "==> Running instances tagged Project=capstone (expected: none)"
aws ec2 describe-instances --region "$region" \
  --filters Name=tag:Project,Values=capstone Name=instance-state-name,Values=pending,running,stopping,stopped \
  --query 'Reservations[].Instances[].InstanceId' --output text
echo "Teardown finished."
