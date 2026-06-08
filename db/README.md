# db/ — Banco de dados (PostgreSQL)

- `migrations/` — schema versionado (ver [`docs/ARQUITETURA.md`](../docs/ARQUITETURA.md) §3.6). Usa tipos nativos `CIDR/INET/MACADDR/CITEXT` que sustentam a validação de rede.
- `seed.sql` — estado inicial garantido (andar, sala, monitor, máquinas) + o "botão do furto" pré-conectado para a demo.

Roda no container Postgres da EC2 Linux. Acesso via Npgsql a partir do app .NET Framework.
