#!/bin/bash
# Boot da EC2 Linux: Docker + Postgres 16 + schema/seed (puxados do S3).
set -x
exec > /var/log/monitoria-bootstrap.log 2>&1

dnf install -y docker postgresql15
systemctl enable --now docker

docker run -d --name pg --restart always \
  -e POSTGRES_PASSWORD=dev -e POSTGRES_DB=monitoria \
  -p 5432:5432 postgres:16-alpine

# espera o Postgres aceitar conexões
for i in $(seq 1 40); do
  docker exec pg pg_isready -U postgres -d monitoria && break
  sleep 3
done

# baixa os SQLs do bucket de artefatos e aplica
mkdir -p /root/db
aws s3 cp "s3://${bucket}/db/" /root/db/ --recursive --region ${region}

export PGPASSWORD=dev
psql -h localhost -U postgres -d monitoria -f /root/db/0001_init.sql
psql -h localhost -U postgres -d monitoria -f /root/db/seed.sql

echo "ok" > /root/monitoria-db-ready
