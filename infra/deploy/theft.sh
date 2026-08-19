#!/bin/bash
# Toggle the component-theft simulation on student PC 01 in lab 202.
# The control worker omits a RAM module on its next cycle and triggers a dashboard alert.
# Usage: bash infra/deploy/theft.sh on|off
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

ACTION=${1:-on}
AWS_PROFILE_OPT=${AWS_PROFILE:+"--profile $AWS_PROFILE"}
AWS_REGION_NAME=${AWS_REGION:-sa-east-1}
PROF="$AWS_PROFILE_OPT --region $AWS_REGION_NAME"

if [ -z "$CONTROL" ]; then
  CONTROL=$(terraform -chdir="$SCRIPT_DIR/.." output -raw control_instance_id 2>/dev/null || echo "")
fi

if [ -z "$CONTROL" ]; then
  echo "Error: CONTROL instance ID could not be determined. Run 'terraform apply' or set CONTROL environment variable." >&2
  exit 1
fi

if [ "$ACTION" = "on" ]; then
  CMD="Set-Content -Path C:\\monitoria-control\\theft.flag -Value '10.3.22.101|RAM-8GB-SN-BBB222' -Encoding ASCII"
else
  CMD='Clear-Content -Path C:\monitoria-control\theft.flag -ErrorAction SilentlyContinue'
fi

CID=$(aws ssm send-command $PROF --instance-ids $CONTROL --document-name AWS-RunPowerShellScript --parameters "commands=[\"$CMD\"]" --query Command.CommandId --output text)
echo "theft simulation $ACTION submitted (command $CID); dashboard updates in approximately 30 seconds"
