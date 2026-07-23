#!/bin/bash
# Rebuild, publish, and redeploy the worker to the control node, then print worker.log.
set -e
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR/../.."
export PYTHONUTF8=1 PYTHONIOENCODING=utf-8
BUCKET=monitoria-fiap-artifacts-42ca4320
CONTROL=i-0c4b2f35218764d82
W=app/src/Monitoria.ControlWorker
PROF="--profile fiap-hackathon --region sa-east-1"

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
