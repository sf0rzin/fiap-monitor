param([Parameter(Mandatory = $true)][string]$ZipUrl)
# Deploy do .NET worker no SERVIDOR DE CONTROLE (via SSM). Baixa o binário
# self-contained, instala como tarefa agendada (SYSTEM, auto-restart) e sobe.
$ErrorActionPreference = "Stop"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

New-Item -ItemType Directory -Force -Path C:\monitoria-control | Out-Null
Stop-ScheduledTask -TaskName MonitoriaControlWorker -ErrorAction SilentlyContinue

Invoke-WebRequest -Uri $ZipUrl -OutFile C:\monitoria-control\worker.zip -UseBasicParsing
Get-ChildItem C:\monitoria-control -Exclude worker.log, worker.zip | Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
Add-Type -AssemblyName System.IO.Compression.FileSystem
[System.IO.Compression.ZipFile]::ExtractToDirectory("C:\monitoria-control\worker.zip", "C:\monitoria-control")

[Environment]::SetEnvironmentVariable("BASE_URL", "http://10.0.1.83", "Machine")
[Environment]::SetEnvironmentVariable("AWS_REGION", "sa-east-1", "Machine")
[Environment]::SetEnvironmentVariable("CMD_LOOP", "1", "Machine") # liga o loop de comandos (ligar/desligar)

# Conta de serviço local dedicada — NUNCA SYSTEM: NTLM outbound como LocalSystem
# falha (0x8009030d, "logon session does not exist"). Um usuário real cria sessão de
# logon válida pro Negotiate. É também a prática correta em produção (least-privilege).
$svcUser = "monitoria"
$chars = [char[]](( 48..57) + (65..90) + (97..122))
$svcPw = (-join (1..20 | ForEach-Object { $chars | Get-Random })) + "Aa9#"
$svcSec = ConvertTo-SecureString $svcPw -AsPlainText -Force
if (Get-LocalUser -Name $svcUser -ErrorAction SilentlyContinue) { Set-LocalUser -Name $svcUser -Password $svcSec }
else { New-LocalUser -Name $svcUser -Password $svcSec -AccountNeverExpires -PasswordNeverExpires | Out-Null }
Add-LocalGroupMember -Group Administrators -Member $svcUser -ErrorAction SilentlyContinue

$act = New-ScheduledTaskAction -Execute "cmd.exe" -Argument "/c C:\monitoria-control\Monitoria.ControlWorker.exe >> C:\monitoria-control\worker.log 2>&1"
$trg = New-ScheduledTaskTrigger -AtStartup
$set = New-ScheduledTaskSettingsSet -StartWhenAvailable -RestartCount 999 -RestartInterval (New-TimeSpan -Minutes 1)
Register-ScheduledTask -TaskName MonitoriaControlWorker -Action $act -Trigger $trg -Settings $set -User $svcUser -Password $svcPw -RunLevel Highest -Force | Out-Null

Clear-Content C:\monitoria-control\worker.log -ErrorAction SilentlyContinue
Start-ScheduledTask -TaskName MonitoriaControlWorker
Start-Sleep -Seconds 25
Write-Output "===== worker.log ====="
Get-Content C:\monitoria-control\worker.log -Tail 50 -ErrorAction SilentlyContinue
