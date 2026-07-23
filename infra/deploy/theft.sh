#!/bin/bash
# Toggle the component-theft simulation on student PC 01 in lab 202.
# The control worker omits a RAM module on its next cycle and triggers a dashboard alert.
# Usage: bash infra/deploy/theft.sh on|off
ACTION=${1:-on}
PROF="--profile fiap-hackathon --region sa-east-1"; CONTROL=i-0c4b2f35218764d82
if [ "$ACTION" = "on" ]; then
  CMD="Set-Content -Path C:\\monitoria-control\\theft.flag -Value '10.3.22.101|RAM-8GB-SN-BBB222' -Encoding ASCII"
else
  CMD='Clear-Content -Path C:\monitoria-control\theft.flag -ErrorAction SilentlyContinue'
fi
CID=$(aws ssm send-command $PROF --instance-ids $CONTROL --document-name AWS-RunPowerShellScript --parameters "commands=[\"$CMD\"]" --query Command.CommandId --output text)
echo "theft simulation $ACTION submitted (command $CID); dashboard updates in approximately 30 seconds"
