#!/bin/bash
# Start the demo instances and wait for the web application to respond.
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

AWS_PROFILE_OPT=${AWS_PROFILE:+"--profile $AWS_PROFILE"}
AWS_REGION_NAME=${AWS_REGION:-sa-east-1}
PROF="$AWS_PROFILE_OPT --region $AWS_REGION_NAME"

if [ -z "$WEB" ] || [ -z "$DB" ] || [ -z "$CONTROL" ]; then
  WEB=$(terraform -chdir="$SCRIPT_DIR/.." output -raw web_instance_id 2>/dev/null || echo "")
  DB=$(terraform -chdir="$SCRIPT_DIR/.." output -raw db_instance_id 2>/dev/null || echo "")
  CONTROL=$(terraform -chdir="$SCRIPT_DIR/.." output -raw control_instance_id 2>/dev/null || echo "")
  LAB_PCS=$(terraform -chdir="$SCRIPT_DIR/.." output -json sala202_pc_ids 2>/dev/null | jq -r 'values[]' 2>/dev/null || echo "")
  CF_URL=$(terraform -chdir="$SCRIPT_DIR/.." output -raw cloudfront_url 2>/dev/null || echo "")
  WEB_IP=$(terraform -chdir="$SCRIPT_DIR/.." output -raw web_public_ip 2>/dev/null || echo "")
fi

INSTANCES="$DB $WEB $CONTROL $LAB_PCS"
INSTANCES=$(echo "$INSTANCES" | xargs)

if [ -z "$INSTANCES" ]; then
  echo "Error: No instance IDs found. Make sure Terraform has been applied or instances are specified." >&2
  exit 1
fi

echo "Starting instances (DB, Web, Control, Lab 202)..."
aws ec2 start-instances $PROF --instance-ids $INSTANCES --output text >/dev/null

echo "Waiting for the web application (approximately 2-4 minutes)..."
for i in $(seq 1 40); do
  if [ -n "$WEB_IP" ]; then
    code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 8 "http://${WEB_IP}/" 2>/dev/null || echo "")
    if [ "$code" = "200" ]; then echo "Web OK (HTTP 200)"; break; fi
  fi
  sleep 10
done

echo ""
if [ -n "$CF_URL" ]; then
  echo "Demo available at: $CF_URL"
fi
echo "(Lab PCs may need another 2-3 minutes before WinRM health appears)"
