<#
  relay-sim.ps1 — Simulador do SERVIDOR-RELAY (pull-only).
  Em PRODUÇÃO, o relay roda dentro da rede que alcança as salas: puxa a fila do back e,
  para cada comando, dispara o magic packet (WoL, a partir do .100 da sala) ou o
  shutdown.exe (no PC-alvo, que também faz long-poll). Aqui simulamos a execução e
  confirmamos (ACK) — o back reflete o estado de energia no dashboard.

  O monitor NUNCA fala com o relay; o relay só fala com o back, autenticado por segredo.
#>
[CmdletBinding()]
param(
  [string]$Base = "http://localhost:8080",
  [string]$Secret = "fiap-relay-dev-secret",
  [int]$Iteracoes = 3
)

$ErrorActionPreference = 'Stop'
$headers = @{ 'X-Relay-Secret' = $Secret }

for ($i = 1; $i -le $Iteracoes; $i++) {
  $resp = Invoke-WebRequest -Uri "$Base/Relay/Fila" -Headers $headers -Method Get -UseBasicParsing -TimeoutSec 20
  $parsed = [string]$resp.Content | ConvertFrom-Json
  $fila = @()
  if ($parsed -is [System.Array]) {
    $fila = $parsed
  } elseif ($null -ne $parsed -and ($parsed.Id -is [System.Array])) {
    # Em alguns contextos o PS 5.1 colapsa o array JSON num objeto colunar — re-expande.
    $n = @($parsed.Id).Count
    for ($x = 0; $x -lt $n; $x++) {
      $fila += [pscustomobject]@{ Id = $parsed.Id[$x]; Tipo = $parsed.Tipo[$x]; Ip = $parsed.Ip[$x]; MaquinaId = $parsed.MaquinaId[$x] }
    }
  } elseif ($null -ne $parsed) {
    $fila = @($parsed)
  }
  "[$i] fila: $($fila.Count) comando(s)"
  if ($fila.Count -eq 0) { Start-Sleep -Seconds 1; continue }

  for ($k = 0; $k -lt $fila.Count; $k++) {
    $cmd  = $fila[$k]
    $cid  = [int64]"$($cmd.Id)"
    $tipo = "$($cmd.Tipo)"
    $ip   = "$($cmd.Ip)"
    "    executando '$tipo' na maquina $ip (id=$cid)"
    $body = @{ id = $cid; status = 'executado'; resultado = @{ via = 'relay-sim'; ip = $ip } } | ConvertTo-Json -Compress
    Invoke-WebRequest -Uri "$Base/Relay/Ack" -Headers $headers -Method Post -Body $body -ContentType 'application/json' -UseBasicParsing -TimeoutSec 20 | Out-Null
  }
}
"relay-sim: concluido"
