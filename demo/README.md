# demo/ — Simulação das salas

Reproduz as salas isoladas na AWS/local com containers.

- `docker-compose.yml` — containers `pwsh` (PCs fake) rodando o mesmo `healthcheck.ps1` de produção. **Dois containers na mesma bridge Docker** provam o **WoL L2 real** (magic packet byte-a-byte).
- `pc-fixtures/` — inventário por "PC" (JSON editável). Remover um pente de RAM no fixture dispara o **alerta de furto** de forma determinística.
- `seed/` — estado inicial determinístico: 1 andar, 1 sala, 1 monitor, 3 PCs.

> Honestidade técnica: a AWS não entrega broadcast L2 entre subnets, então o WoL "entre salas" é **orquestração simulada** (`docker start`), **rotulada como tal**. O magic packet real é provado na bridge. Ver [`docs/ARQUITETURA.md`](../docs/ARQUITETURA.md) §6.3.
