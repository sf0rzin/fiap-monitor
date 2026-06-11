#!/bin/bash
# Para todas as instâncias da demo (economia). Uso: bash infra/deploy/stop-demo.sh
# Os dados (SQL Server, config do IIS, worker) ficam salvos; start-demo.sh religa tudo.
PROF="--profile fiap-hackathon --region sa-east-1"
IDS="i-08ef41840ac44bd2e i-0798a71c32ec8477e i-0c4b2f35218764d82 i-0d9b506ae2a1d4abb i-072d502091cb9777b i-0a3aeb4abfed62a39 i-0e1c1a0778070e9ac"
aws ec2 stop-instances $PROF --instance-ids $IDS --query "StoppingInstances[].{Id:InstanceId,State:CurrentState.Name}" --output text
echo "instancias parando."
