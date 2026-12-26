$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$rootDir = Split-Path -Parent $PSScriptRoot
$launcherBat = Join-Path $rootDir 'JOUER_MAWA_RIVALS.bat'
if (-not (Test-Path $launcherBat)) {
    Write-Host '[ERREUR] JOUER_MAWA_RIVALS.bat introuvable.' -ForegroundColor Red
    exit 1
}

$baseKey = 'HKCU:\Software\Classes\mawarivals'
$cmdKey = Join-Path $baseKey 'shell\open\command'

New-Item -Path $baseKey -Force | Out-Null
Set-ItemProperty -Path $baseKey -Name '(Default)' -Value 'URL:MAWA RIVALS Salon Invite'
Set-ItemProperty -Path $baseKey -Name 'URL Protocol' -Value ''

New-Item -Path $cmdKey -Force | Out-Null
# Pass clicked mawarivals://join?code=XXXX straight to JOUER_MAWA_RIVALS.bat -> Godot!
$cmdVal = ('cmd.exe /c ""' + $launcherBat + '" "%1""')
Set-ItemProperty -Path $cmdKey -Name '(Default)' -Value $cmdVal

Write-Host '[OK] Protocole Windows mawarivals:// enregistre avec succes !' -ForegroundColor Green
Write-Host ('     Handler : ' + $cmdVal) -ForegroundColor Cyan
Write-Host '     Cliquer sur un lien mawarivals://join?code=XXXX ouvrira MAWA RIVALS directement dans le salon !' -ForegroundColor Yellow
exit 0
