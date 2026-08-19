#!/bin/bash
# Stop every demo instance to reduce cost. SQL Server, IIS, and worker data persist.
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

AWS_PROFILE_OPT=${AWS_PROFILE:+"--profile $AWS_PROFILE"}
AWS_REGION_NAME=${AWS_REGION:-sa-east-1}
PROF="$AWS_PROFILE_OPT --region $AWS_REGION_NAME"

if [ -z "$IDS" ]; then
  WEB=$(terraform -chdir="$SCRIPT_DIR/.." output -raw web_instance_id 2>/dev/null || echo "")
  DB=$(terraform -chdir="$SCRIPT_DIR/.." output -raw db_instance_id 2>/dev/null || echo "")
  CONTROL=$(terraform -chdir="$SCRIPT_DIR/.." output -raw control_instance_id 2>/dev/null || echo "")
  LAB_PCS=$(terraform -chdir="$SCRIPT_DIR/.." output -json sala202_pc_ids 2>/dev/null | jq -r 'values[]' 2>/dev/null || echo "")
  IDS="$WEB $DB $CONTROL $LAB_PCS"
  IDS=$(echo "$IDS" | xargs)
fi

if [ -n "$IDS" ]; then
  aws ec2 stop-instances $PROF --instance-ids $IDS --query "StoppingInstances[].{Id:InstanceId,State:CurrentState.Name}" --output text
  echo "Instances are stopping."
else
  echo "Error: No instance IDs found to stop. Set IDS environment variable or ensure Terraform is applied." >&2
  exit 1
fi
