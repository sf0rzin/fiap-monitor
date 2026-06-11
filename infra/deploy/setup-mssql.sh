#!/bin/bash
# Sobe o SQL Server 2022 (Developer, grátis) em container no box Linux e aplica
# schema + seed. Roda via SSM no db EC2. Arg: $1 = nome do bucket S3.
set -x
PW='Monitoria!Dev2026'
BUCKET="$1"

# 1) container do SQL Server (Developer = full, sem licença, não-produção)
docker rm -f mssql 2>/dev/null || true
docker run -d --name mssql --restart always \
  -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD="$PW" -e MSSQL_PID=Developer \
  -p 1433:1433 mcr.microsoft.com/mssql/server:2022-latest

# 2) baixa os SQLs do S3
mkdir -p /root/mssql
aws s3 cp "s3://$BUCKET/mssql/" /root/mssql/ --recursive --region sa-east-1

# 3) espera o SQL Server aceitar conexões
ok=0
for i in $(seq 1 40); do
  if docker run --rm --network host mcr.microsoft.com/mssql-tools \
       /opt/mssql-tools/bin/sqlcmd -S 127.0.0.1,1433 -U sa -P "$PW" -Q "SELECT 1" >/dev/null 2>&1; then
    ok=1; break
  fi
  sleep 5
done
echo "ready=$ok"

# 4) cria a base e aplica schema + seed
run() { docker run --rm --network host -v /root/mssql:/sql mcr.microsoft.com/mssql-tools \
          /opt/mssql-tools/bin/sqlcmd -S 127.0.0.1,1433 -U sa -P "$PW" "$@"; }
run -Q "IF DB_ID('monitoria') IS NOT NULL BEGIN ALTER DATABASE monitoria SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE monitoria; END"
run -Q "CREATE DATABASE monitoria"
run -d monitoria -i /sql/0001_init.sql
run -d monitoria -i /sql/seed.sql
run -d monitoria -i /sql/seed-202.sql

echo "=== verifica ==="
run -d monitoria -Q "SET NOCOUNT ON; SELECT numero FROM sala ORDER BY numero; SELECT COUNT(*) AS maquinas FROM maquina"
