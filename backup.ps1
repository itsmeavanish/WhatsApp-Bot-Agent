# Backup Avotangi Postgres DB. Run from project root (PowerShell).
# Usage: .\backup.ps1 [output_dir]

param([string]$OutDir = "backups")
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$File = Join-Path $OutDir ("avotangi_bot_{0:yyyyMMdd_HHmmss}.sql" -f (Get-Date))
docker exec avotangi-postgres pg_dump -U n8n -d avotangi_bot --no-owner --no-acl | Set-Content -Path $File -Encoding UTF8
Write-Host "Backup written to $File"
