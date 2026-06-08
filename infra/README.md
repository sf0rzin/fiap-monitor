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

## Estado atual

✅ **Fundação** (`plan` verificado contra a AWS — 12 recursos, custo ~zero): VPC `10.0.0.0/16` + bloco secundário `10.3.0.0/16` (espelha o real), subnet pública, subnet de sala **isolada** (sem rota `0.0.0.0/0`), SGs (`sg-relay` e `sg-sala` que só aceita do relay) e AWS Budgets.

🚧 **A vir:** EC2 Windows (web/IIS), EC2 Linux (relay/Postgres/fake-PCs), CloudFront/ACM, stop automático às 22h.

## Como rodar

```bash
terraform -chdir=infra init
terraform -chdir=infra plan
terraform -chdir=infra apply      # cria a infra (usa o profile fiap-hackathon)
terraform -chdir=infra destroy    # derruba tudo (rode no fim do dia)
```

