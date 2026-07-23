#!/bin/bash
# Bootstrap Linux EC2 with Docker, PostgreSQL 16, and database scripts from S3.
set -x
exec > /var/log/monitoria-bootstrap.log 2>&1

dnf install -y docker postgresql15
systemctl enable --now docker

docker run -d --name pg --restart always \
  -e POSTGRES_PASSWORD=dev -e POSTGRES_DB=monitoria \
  -p 5432:5432 postgres:16-alpine

# Wait until PostgreSQL accepts connections.
for i in $(seq 1 40); do
  docker exec pg pg_isready -U postgres -d monitoria && break
  sleep 3
done

# Download and apply SQL scripts from the artifact bucket.
mkdir -p /root/db
aws s3 cp "s3://${bucket}/db/" /root/db/ --recursive --region ${region}

export PGPASSWORD=dev
psql -h localhost -U postgres -d monitoria -f /root/db/0001_init.sql
psql -h localhost -U postgres -d monitoria -f /root/db/seed.sql

echo "ok" > /root/monitoria-db-ready
