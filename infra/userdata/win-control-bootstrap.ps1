<powershell>
# ============================================================================
# Boot do SERVIDOR DE CONTROLE (Windows) — o ÚNICO nó que alcança a sala.
# Roda o .NET worker (deploy via SSM depois). Fala WinRM/CIM NATIVO com os PCs
# e usa a API de energia da AWS pra "ligar" (simula o WoL fielmente).
# Sem inbound da internet — só RDP admin.
# ============================================================================
Start-Transcript -Path C:\control-bootstrap.log -Append

# WinRM client ligado p/ podermos setar TrustedHosts (workgroup NTLM).
Enable-PSRemoting -Force -SkipNetworkProfileCheck

# Os PCs da sala são workgroup -> precisam estar em TrustedHosts p/ NTLM/Negotiate.
Set-Item WSMan:\localhost\Client\TrustedHosts -Value "10.3.22.100,10.3.22.101,10.3.22.102" -Force

# Pasta do worker (o binário self-contained .NET 8 chega via SSM/S3).
New-Item -ItemType Directory -Force -Path C:\monitoria-control | Out-Null

"ready" | Set-Content -Path C:\control-bootstrap-done.txt
Stop-Transcript
</powershell>
<persist>false</persist>
