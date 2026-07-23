#!/bin/bash
# Start SQL Server 2022 Developer in a container and apply the schema and seed data.
# Run through SSM on the database EC2 instance. Argument $1 is the S3 bucket name.
set -x
PW='Monitoria!Dev2026'
BUCKET="$1"

# 1) Start SQL Server Developer for non-production use.
docker rm -f mssql 2>/dev/null || true
docker run -d --name mssql --restart always \
  -e ACCEPT_EULA=Y -e MSSQL_SA_PASSWORD="$PW" -e MSSQL_PID=Developer \
  -p 1433:1433 mcr.microsoft.com/mssql/server:2022-latest

# 2) Download SQL scripts from S3.
mkdir -p /root/mssql
aws s3 cp "s3://$BUCKET/mssql/" /root/mssql/ --recursive --region sa-east-1

# 3) Wait until SQL Server accepts connections.
ok=0
for i in $(seq 1 40); do
  if docker run --rm --network host mcr.microsoft.com/mssql-tools \
       /opt/mssql-tools/bin/sqlcmd -S 127.0.0.1,1433 -U sa -P "$PW" -Q "SELECT 1" >/dev/null 2>&1; then
    ok=1; break
  fi
  sleep 5
done
echo "ready=$ok"

# 4) Recreate the database and apply its schema and seed data.
run() { docker run --rm --network host -v /root/mssql:/sql mcr.microsoft.com/mssql-tools \
          /opt/mssql-tools/bin/sqlcmd -S 127.0.0.1,1433 -U sa -P "$PW" "$@"; }
run -Q "IF DB_ID('monitoria') IS NOT NULL BEGIN ALTER DATABASE monitoria SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE monitoria; END"
run -Q "CREATE DATABASE monitoria"
run -d monitoria -i /sql/0001_init.sql
run -d monitoria -i /sql/seed.sql
run -d monitoria -i /sql/seed-202.sql

echo "=== verify ==="
run -d monitoria -Q "SET NOCOUNT ON; SELECT numero FROM sala ORDER BY numero; SELECT COUNT(*) AS maquinas FROM maquina"
