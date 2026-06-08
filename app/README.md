# app/ — Aplicação ASP.NET MVC 5

Solução .NET Framework que espelha o intranet da FIAP. Contém o app web + os dois módulos da Monitoria.

```
Monitoria.sln
src/
  Monitoria.Web/      App MVC; _Layout vindo do clone; Areas/Monitoria (Controllers + Views + Hubs SignalR); Auth/ (stub p/ demo)
  Monitoria.Core/     Domínio, máquinas de estado, roteamento por andar, diff de inventário (anti-furto)
  Monitoria.Data/     Acesso a dados (Npgsql/Dapper ou EF), migrations Postgres
  Monitoria.Relay/    Cliente da fila outbound, HMAC, long-poll mTLS
tests/                Unit: roteamento, RBAC, HMAC, diff de inventário
```

Roda em **Windows + IIS**. Ver [`docs/DECISOES.md`](../docs/DECISOES.md) (D-001).
