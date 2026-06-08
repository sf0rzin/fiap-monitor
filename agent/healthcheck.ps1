<#
  healthcheck.ps1 — Agente de health (zero-install; entregue por GPO/Scheduled Task).
  Em PRODUÇÃO a identidade e o inventário vêm de Get-CimInstance (Win32_Processor,
  Win32_PhysicalMemory, Win32_DiskDrive, Win32_VideoController, Win32_BIOS...).
  Em DEMO (fake-PC), lemos um fixture JSON com a identidade da máquina + inventário,
  permitindo "remover" um componente e disparar o alerta de furto de forma determinística.

  Assina o corpo com HMAC-SHA256 (peso principal) e faz POST para o endpoint do intranet.
#>
[CmdletBinding()]
param(
  [string]$ApiUrl = "http://localhost:8080/Health/Report",
  [string]$Secret = "fiap-hc-dev-secret-troque-em-prod",
  [Parameter(Mandatory = $true)][string]$Fixture
)

$fx = Get-Content -Raw -Path $Fixture | ConvertFrom-Json

$payload = [ordered]@{
  hostname       = $fx.hostname
  ip             = $fx.ip
  mac            = $fx.mac
  ts             = (Get-Date).ToUniversalTime().ToString('o')
  nonce          = [guid]::NewGuid().ToString()
  online         = $true
  cpu_pct        = [math]::Round((Get-Random -Minimum 5 -Maximum 60), 1)
  mem_pct        = [math]::Round((Get-Random -Minimum 25 -Maximum 70), 1)
  disco_livre_gb = $fx.disco_livre_gb
  temp_cpu_c     = [math]::Round((Get-Random -Minimum 38 -Maximum 60), 1)
  uptime_seg     = 3600
  usuario_logado = $fx.usuario_logado
  componentes    = @($fx.componentes | ForEach-Object { [ordered]@{ tipo = $_.tipo; identificador = $_.identificador } })
}

$json  = $payload | ConvertTo-Json -Depth 6 -Compress
$bytes = [Text.Encoding]::UTF8.GetBytes($json)

$hmac = New-Object System.Security.Cryptography.HMACSHA256
$hmac.Key = [Text.Encoding]::UTF8.GetBytes($Secret)
$sig = (($hmac.ComputeHash($bytes)) | ForEach-Object { $_.ToString('x2') }) -join ''

try {
  $resp = Invoke-WebRequest -Uri $ApiUrl -Method Post -Body $bytes `
    -ContentType 'application/json; charset=utf-8' `
    -Headers @{ 'X-FIAP-Signature' = "sha256=$sig" } -UseBasicParsing -TimeoutSec 20
  "[$($fx.hostname)] HTTP $($resp.StatusCode): $($resp.Content)"
} catch {
  $r = $_.Exception.Response
  if ($r) { "[$($fx.hostname)] HTTP $([int]$r.StatusCode): $((New-Object IO.StreamReader($r.GetResponseStream())).ReadToEnd())" }
  else { "[$($fx.hostname)] ERRO: $($_.Exception.Message)" }
}
