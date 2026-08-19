#!/bin/bash
# Rebuild, package, and redeploy the IIS application through SSM.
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
if [ -z "$WEB" ]; then
  WEB=$(terraform -chdir="$SCRIPT_DIR/.." output -raw web_instance_id 2>/dev/null || echo "")
fi

if [ -z "$BUCKET" ] || [ -z "$WEB" ]; then
  echo "Error: BUCKET or WEB instance ID could not be determined. Run 'terraform apply' or set BUCKET and WEB environment variables." >&2
  exit 1
fi

MSBUILD="${MSBUILD:-/c/Program Files (x86)/Microsoft Visual Studio/2022/BuildTools/MSBuild/Current/Bin/MSBuild.exe}"
W=app/src/Monitoria.Web

echo "== build =="
"$MSBUILD" $W/Monitoria.Web.csproj -t:Build -p:Configuration=Release -nologo -v:m 2>&1 | tail -3
echo "SalaControl.dll in output: $(test -f $W/bin/Monitoria.SalaControl.dll && echo OK || echo MISSING)"

echo "== stage + zip =="
rm -rf $W/deploy-stage $W/monitoria-app.zip
mkdir $W/deploy-stage
cp $W/Web.config $W/Global.asax $W/deploy-stage/
cp -r $W/bin $W/Views $W/Content $W/Scripts $W/deploy-stage/
rm -f $W/deploy-stage/bin/*.xml 2>/dev/null || true
python -c "
import zipfile,os
base='$W/deploy-stage'
with zipfile.ZipFile('$W/monitoria-app.zip','w',zipfile.ZIP_DEFLATED) as z:
    for r,_,fs in os.walk(base):
        for f in fs:
            p=os.path.join(r,f); z.write(p, os.path.relpath(p,base).replace(os.sep,'/'))
"
echo "== upload + deploy =="
aws s3 cp $W/monitoria-app.zip s3://$BUCKET/monitoria-app.zip $PROF --quiet
APP_URL=$(aws s3 presign s3://$BUCKET/monitoria-app.zip --expires-in 3600 $PROF)
python -c "
import json
url='''$APP_URL'''
lines=open('infra/deploy/deploy-app.ps1',encoding='utf-8').read().splitlines()
cmds=['\$appUrl=\"%s\"'%url]+lines
open('ssm-params.json','w').write(json.dumps({'commands':cmds}))
"
CID=$(aws ssm send-command $PROF --instance-ids $WEB --document-name "AWS-RunPowerShellScript" --comment "redeploy app" --parameters file://ssm-params.json --query "Command.CommandId" --output text)
rm -f ssm-params.json
until [ "$(aws ssm get-command-invocation $PROF --command-id $CID --instance-id $WEB --query Status --output text 2>/dev/null)" != "InProgress" ]; do sleep 4; done
aws ssm get-command-invocation $PROF --command-id $CID --instance-id $WEB --query "StandardOutputContent" --output text 2>/dev/null | tr -d '\r'
