# Deploy the application to Windows EC2 through SSM Run Command.
# Download the S3 archive, configure the database connection, and create the IIS site.
$ErrorActionPreference = 'Stop'

$bucket = (Get-Content C:\monitoria-bucket.txt -Raw).Trim()
$dbip   = (Get-Content C:\monitoria-db-ip.txt -Raw).Trim()
$region = (Get-Content C:\monitoria-region.txt -Raw).Trim()
Write-Output "STEP0 bucket=$bucket dbip=$dbip region=$region"

# 1) Download the application from the presigned URL injected by SSM.
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Invoke-WebRequest -Uri $appUrl -OutFile 'C:\monitoria-app.zip' -UseBasicParsing
Write-Output ("STEP1 zip=" + (Test-Path C:\monitoria-app.zip))

# 2) Extract the application.
if (Test-Path 'C:\inetpub\monitoria') { Remove-Item 'C:\inetpub\monitoria\*' -Recurse -Force -ErrorAction SilentlyContinue }
New-Item -ItemType Directory -Force -Path 'C:\inetpub\monitoria' | Out-Null
Expand-Archive -Path 'C:\monitoria-app.zip' -DestinationPath 'C:\inetpub\monitoria' -Force
Write-Output ("STEP2 webconfig=" + (Test-Path C:\inetpub\monitoria\Web.config))

# 3) Point the connection string to SQL Server on the Linux EC2 host.
$wc = 'C:\inetpub\monitoria\Web.config'
[xml]$x = Get-Content $wc
foreach ($a in $x.configuration.connectionStrings.add) {
  if ($a.name -eq 'Monitoria') { $a.connectionString = "Server=$dbip,1433;Database=monitoria;User Id=sa;Password=Monitoria!Dev2026;TrustServerCertificate=True;Encrypt=False" }
}
$x.Save($wc)
Write-Output "STEP3 connstring set"

# 4) Grant read and execute permissions to the application pool.
icacls 'C:\inetpub\monitoria' /grant 'IIS_IUSRS:(OI)(CI)RX' /T | Out-Null

# 5) Recreate the IIS site on port 80 with .NET Framework 4.0.
Import-Module WebAdministration
if (Test-Path 'IIS:\Sites\Monitoria')   { Remove-Website -Name 'Monitoria' }
if (Test-Path 'IIS:\AppPools\Monitoria') { Remove-WebAppPool -Name 'Monitoria' }
New-WebAppPool -Name 'Monitoria' | Out-Null
Set-ItemProperty 'IIS:\AppPools\Monitoria' -Name managedRuntimeVersion -Value 'v4.0'
New-Website -Name 'Monitoria' -Port 80 -PhysicalPath 'C:\inetpub\monitoria' -ApplicationPool 'Monitoria' -Force | Out-Null
Start-Website -Name 'Monitoria'
Write-Output "STEP4 site created"

# 6) Run a local smoke test; the first request compiles Razor views.
Start-Sleep -Seconds 5
try {
  $r = Invoke-WebRequest 'http://localhost/' -UseBasicParsing -TimeoutSec 90
  Write-Output ("STEP5 LOCAL HTTP " + $r.StatusCode)
} catch {
  Write-Output ("STEP5 ERR " + $_.Exception.Message)
}
