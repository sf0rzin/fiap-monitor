# Deploy do app na EC2 Windows (executado via SSM RunCommand).
# Baixa o zip do S3, extrai, aponta a connection string pro Postgres da EC2 Linux e cria o site no IIS.
$ErrorActionPreference = 'Stop'

$bucket = (Get-Content C:\monitoria-bucket.txt -Raw).Trim()
$dbip   = (Get-Content C:\monitoria-db-ip.txt -Raw).Trim()
$region = (Get-Content C:\monitoria-region.txt -Raw).Trim()
Write-Output "STEP0 bucket=$bucket dbip=$dbip region=$region"

# 1) baixa o app via URL pré-assinada ($appUrl é injetado no topo no envio do SSM)
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -Uri $appUrl -OutFile 'C:\monitoria-app.zip' -UseBasicParsing
Write-Output ("STEP1 zip=" + (Test-Path C:\monitoria-app.zip))

# 2) extrai
if (Test-Path 'C:\inetpub\monitoria') { Remove-Item 'C:\inetpub\monitoria\*' -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path 'C:\inetpub\monitoria' | Out-Null
Expand-Archive -Path 'C:\monitoria-app.zip' -DestinationPath 'C:\inetpub\monitoria' -Force
Write-Output ("STEP2 webconfig=" + (Test-Path C:\inetpub\monitoria\Web.config))

# 3) reescreve a connection string -> Postgres da EC2 Linux
$wc = 'C:\inetpub\monitoria\Web.config'
[xml]$x = Get-Content $wc
foreach ($a in $x.configuration.connectionStrings.add) {
  if ($a.name -eq 'Monitoria') { $a.connectionString = "Server=$dbip,1433;Database=monitoria;User Id=sa;Password=Monitoria!Dev2026;TrustServerCertificate=True;Encrypt=False" }
}
$x.Save($wc)
Write-Output "STEP3 connstring set"

# 4) permissões pro app pool
icacls 'C:\inetpub\monitoria' /grant 'IIS_IUSRS:(OI)(CI)RX' /T | Out-Null

# 5) cria/reseta o site no IIS (porta 80, .NET v4.0)
Import-Module WebAdministration
if (Test-Path 'IIS:\Sites\Monitoria')   { Remove-Website -Name 'Monitoria' }
if (Test-Path 'IIS:\AppPools\Monitoria') { Remove-WebAppPool -Name 'Monitoria' }
New-WebAppPool -Name 'Monitoria' | Out-Null
Set-ItemProperty 'IIS:\AppPools\Monitoria' -Name managedRuntimeVersion -Value 'v4.0'
New-Website -Name 'Monitoria' -Port 80 -PhysicalPath 'C:\inetpub\monitoria' -ApplicationPool 'Monitoria' -Force | Out-Null
Start-Website -Name 'Monitoria'
Write-Output "STEP4 site criado"

# 6) teste local (primeiro request compila o Razor)
Start-Sleep -Seconds 5
try {
  $r = Invoke-WebRequest 'http://localhost/' -UseBasicParsing -TimeoutSec 90
  Write-Output ("STEP5 LOCAL HTTP " + $r.StatusCode)
} catch {
  Write-Output ("STEP5 ERR " + $_.Exception.Message)
}
