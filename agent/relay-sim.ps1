<#
  relay-sim.ps1 — Pull-only relay server simulator.
  In production, the relay runs inside the network that can reach the labs. It pulls
  commands from the backend, sends a WoL magic packet from the lab gateway, or runs
  shutdown.exe on the target PC. This script simulates execution and acknowledgement.

  The monitor never contacts the relay directly. The relay only contacts the backend.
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
    # PowerShell 5.1 may collapse the JSON array into a column-shaped object; expand it again.
    $n = @($parsed.Id).Count
    for ($x = 0; $x -lt $n; $x++) {
      $fila += [pscustomobject]@{ Id = $parsed.Id[$x]; Tipo = $parsed.Tipo[$x]; Ip = $parsed.Ip[$x]; MaquinaId = $parsed.MaquinaId[$x] }
    }
  } elseif ($null -ne $parsed) {
    $fila = @($parsed)
  }
  "[$i] queue: $($fila.Count) command(s)"
  if ($fila.Count -eq 0) { Start-Sleep -Seconds 1; continue }

  for ($k = 0; $k -lt $fila.Count; $k++) {
    $cmd  = $fila[$k]
    $cid  = [int64]"$($cmd.Id)"
    $tipo = "$($cmd.Tipo)"
    $ip   = "$($cmd.Ip)"
    "    executing '$tipo' on machine $ip (id=$cid)"
    $body = @{ id = $cid; status = 'executado'; resultado = @{ via = 'relay-sim'; ip = $ip } } | ConvertTo-Json -Compress
    Invoke-WebRequest -Uri "$Base/Relay/Ack" -Headers $headers -Method Post -Body $body -ContentType 'application/json' -UseBasicParsing -TimeoutSec 20 | Out-Null
  }
}
"relay-sim: finished"
