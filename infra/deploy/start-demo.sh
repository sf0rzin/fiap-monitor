#!/bin/bash
# Start the demo instances and wait for the web application to respond.
PROF="--profile fiap-hackathon --region sa-east-1"
WEB=i-08ef41840ac44bd2e; DB=i-0798a71c32ec8477e; CONTROL=i-0c4b2f35218764d82
PROFPC=i-0d9b506ae2a1d4abb; ALN1=i-072d502091cb9777b; ALN2=i-0a3aeb4abfed62a39

echo "starting the database, web host, control server, and three lab 202 PCs..."
aws ec2 start-instances $PROF --instance-ids $DB $WEB $CONTROL $PROFPC $ALN1 $ALN2 --output text >/dev/null

echo "waiting for the web application (approximately 2-4 minutes)..."
for i in $(seq 1 40); do
  code=$(curl -s -o /dev/null -w "%{http_code}" --max-time 8 http://54.233.123.188/ 2>/dev/null)
  if [ "$code" = "200" ]; then echo "web OK (HTTP 200)"; break; fi
  sleep 10
done

echo ""
echo "demo available at: https://d2b6d3fit1ofv7.cloudfront.net/"
echo "(lab PCs may need another 2-3 minutes before WinRM health appears)"
