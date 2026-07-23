#!/bin/bash
# Stop every demo instance to reduce cost. SQL Server, IIS, and worker data persist.
PROF="--profile fiap-hackathon --region sa-east-1"
IDS="i-08ef41840ac44bd2e i-0798a71c32ec8477e i-0c4b2f35218764d82 i-0d9b506ae2a1d4abb i-072d502091cb9777b i-0a3aeb4abfed62a39 i-0e1c1a0778070e9ac"
aws ec2 stop-instances $PROF --instance-ids $IDS --query "StoppingInstances[].{Id:InstanceId,State:CurrentState.Name}" --output text
echo "instances are stopping."
