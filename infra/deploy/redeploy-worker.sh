#!/bin/bash
# Rebuild, publish, and redeploy the worker to the control node, then print worker.log.
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8

AWS_PROFILE_OPT=${AWS_PROFILE:+"--profile $AWS_PROFILE"}
AWS_REGION_NAME=${AWS_REGION:-sa-east-1}
PROF="$AWS_PROFILE_OPT --region $AWS_REGION_NAME"

# Discover dynamic infrastructure identifiers from Terraform output or environment variables
if [ -z "$BUCKET" ]; then
  BUCKET=$(terraform -chdir="$SCRIPT_DIR/.." output -raw artifacts_bucket 2>/dev/null || echo "")
fi
if [ -z "$CONTROL" ]; then
  CONTROL=$(terraform -chdir="$SCRIPT_DIR/.." output -raw control_instance_id 2>/dev/null || echo "")
fi

if [ -z "$BUCKET" ] || [ -z "$CONTROL" ]; then
  echo "Error: BUCKET or CONTROL instance ID could not be determined. Run 'terraform apply' or set BUCKET and CONTROL environment variables." >&2
  exit 1
fi

W=app/src/Monitoria.ControlWorker

echo "== publish =="
dotnet publish $W/Monitoria.ControlWorker.csproj -c Release -r win-x64 --self-contained true -o $W/publish -nologo 2>&1 | tail -2
powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.IO.Compression.FileSystem; Remove-Item '$W/worker.zip' -EA SilentlyContinue; [System.IO.Compression.ZipFile]::CreateFromDirectory('$W/publish','$W/worker.zip')"
echo "== upload =="
aws s3 cp $W/worker.zip s3://$BUCKET/worker.zip $PROF --quiet
ZIP_URL=$(aws s3 presign s3://$BUCKET/worker.zip --expires-in 3600 $PROF)
DEP_URL=$(aws s3 presign s3://$BUCKET/deploy-control.ps1 --expires-in 3600 $PROF)
python -c "
import json
d='''$DEP_URL'''; z='''$ZIP_URL'''
cmds=[
 '[Net.ServicePointManager]::SecurityProtocol=[Net.SecurityProtocolType]::Tls12',
 'Invoke-WebRequest -Uri \"%s\" -OutFile C:\\\\deploy-control.ps1 -UseBasicParsing' % d,
 '& C:\\\\deploy-control.ps1 -ZipUrl \"%s\"' % z,
]
open('ssm-params.json','w').write(json.dumps({'commands':cmds}))
"
CID=$(aws ssm send-command $PROF --instance-ids $CONTROL --document-name "AWS-RunPowerShellScript" --comment "redeploy worker" --parameters file://ssm-params.json --query "Command.CommandId" --output text)
rm -f ssm-params.json
echo "== deploy command: $CID (waiting) =="
until [ "$(aws ssm get-command-invocation $PROF --command-id $CID --instance-id $CONTROL --query Status --output text 2>/dev/null)" != "InProgress" ]; do sleep 3; done
aws ssm get-command-invocation $PROF --command-id $CID --instance-id $CONTROL --query "StandardOutputContent" --output text 2>/dev/null | tr -d '\r'
