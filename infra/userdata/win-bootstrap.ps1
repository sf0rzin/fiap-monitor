<powershell>
# Bootstrap Windows EC2 with IIS and ASP.NET 4.8. SSM deploys the application later.
Start-Transcript -Path C:\monitoria-bootstrap.log -Append

Install-WindowsFeature -Name Web-Server, Web-Asp-Net45, Web-Net-Ext45, Web-ISAPI-Ext, Web-ISAPI-Filter, NET-Framework-45-ASPNET, Web-Mgmt-Console, Web-Http-Redirect

# Persist deployment metadata for the SSM script.
Set-Content -Path C:\monitoria-db-ip.txt   -Value "${db_private_ip}"
Set-Content -Path C:\monitoria-bucket.txt  -Value "${bucket}"
Set-Content -Path C:\monitoria-region.txt  -Value "${region}"

# Remove the default site to release port 80.
Import-Module WebAdministration
if (Test-Path 'IIS:\Sites\Default Web Site') { Remove-Website -Name 'Default Web Site' }

New-Item -ItemType Directory -Force -Path C:\inetpub\monitoria | Out-Null
"ready" | Set-Content -Path C:\monitoria-bootstrap-done.txt
Stop-Transcript
</powershell>
<persist>false</persist>
