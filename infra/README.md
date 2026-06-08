# infra/ — Terraform (AWS, sa-east-1)

Infra de **demonstração** (não produção). Tudo desligável — `terraform destroy` é teardown total.

Topologia:
- **VPC** `10.0.0.0/16` + subnets privadas por sala (`10.3.{andar}.0/24`) provando isolamento.
- **EC2 Windows** (web/IIS + ASP.NET MVC 5 + SignalR) atrás de **CloudFront** (TLS via ACM).
- **EC2 Linux** (`t4g.small`): PostgreSQL (container) + serviço relay + fake-PCs.
- **Salas** = subnets sem rota de saída; só o SG do relay alcança. `.100` = professor/relay-da-sala.
- **Guarda-corpos:** AWS Budgets (alerta US$5/10) + EventBridge stop 22h.

> ⚠️ Dois ingress de propósito: dashboard do monitor via **CloudFront**; health dos PCs **direto na EC2 pela rede interna** (preserva o `sourceIP` real). Ver [`docs/ARQUITETURA.md`](../docs/ARQUITETURA.md) §7.

Custo estimado: ~US$1–2 por dia de demo. **Lembrar de desligar.**
