#!/bin/bash
# Liga/desliga a simulação de furto no aln01 (10.3.22.101) da sala 202.
# Escreve/limpa a flag no servidor de controle; o worker passa a OMITIR o pente
# de RAM no próximo ciclo (~30s) e o back dispara o alerta de furto no dashboard.
# Uso: bash infra/deploy/furto.sh on|off
ACTION=${1:-on}
PROF="--profile fiap-hackathon --region sa-east-1"; CONTROL=i-0c4b2f35218764d82
if [ "$ACTION" = "on" ]; then
  CMD="Set-Content -Path C:\\monitoria-control\\furto.flag -Value '10.3.22.101|RAM-8GB-SN-BBB222' -Encoding ASCII"
else
  CMD='Clear-Content -Path C:\monitoria-control\furto.flag -ErrorAction SilentlyContinue'
fi
CID=$(aws ssm send-command $PROF --instance-ids $CONTROL --document-name AWS-RunPowerShellScript --parameters "commands=[\"$CMD\"]" --query Command.CommandId --output text)
echo "furto $ACTION enviado (cmd $CID) — efeito no dashboard em ~30s"
