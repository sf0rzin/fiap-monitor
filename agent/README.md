# agent/ — Scripts zero-install (PowerShell)

Scripts entregues por **GPO / Scheduled Task** (nada de pacote .exe/MSI instalado nos PCs).

- `healthcheck.ps1` — coleta via `Get-CimInstance` (CPU/RAM/disco/uptime/inventário+seriais) → assina **HMAC-SHA256** sobre o raw body → `POST /health/report`. Roda no boot + a cada 5 min (jitter).
- `relay-sala.ps1` — roda no **PC do professor `.100`** (sempre ligado, mesma L2 da sala): faz long-poll de saída ao relay, emite o **magic packet** do WoL e executa `shutdown.exe` local. É de onde o WoL "nasce dentro da sala".
- `gpo/` — templates de startup / scheduled task.

Detalhes do protocolo em [`docs/ARQUITETURA.md`](../docs/ARQUITETURA.md) §6.
