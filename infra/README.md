# `infra/` — AWS infrastructure

Terraform provisions a disposable hackathon environment in `sa-east-1`:

- a VPC with an additional `10.3.0.0/16` block that mirrors lab addressing;
- isolated room subnets without an internet route;
- a Windows IIS host for the intranet and FIAP Monitor;
- a Linux host running SQL Server 2022 in a container;
- a Windows control server with no public inbound access;
- Windows lab computers reachable only from the control server;
- CloudFront at the edge, SSM-based deployment, IAM least privilege, and budget alerts.

## Provision

```bash
terraform -chdir=infra init
terraform -chdir=infra plan
terraform -chdir=infra apply
```

## Deploy

```bash
bash infra/deploy/redeploy-web.sh
bash infra/deploy/redeploy-worker.sh
```

## Tear down

```bash
terraform -chdir=infra destroy
```

This environment is a demonstration, not a production deployment. Review the plan, AWS account, region, and expected cost before applying it. See [`docs/ARCHITECTURE.md`](../docs/ARCHITECTURE.md) for trust boundaries and known limitations.
