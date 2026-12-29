$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host '=======================================================================' -ForegroundColor Cyan
Write-Host '  MAWA RIVALS - ENVIRONNEMENT ADMIN SECURISE (SUPABASE)' -ForegroundColor Cyan
Write-Host '=======================================================================' -ForegroundColor Cyan
Write-Host ''

$rootDir = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $rootDir '.env'
$examplePath = Join-Path $rootDir '.env.example'
$outDir = Join-Path $rootDir 'config'
$outPath = Join-Path $outDir 'supabase_config.json'

if (-not (Test-Path $envPath)) {
    if (Test-Path $examplePath) {
        Copy-Item $examplePath $envPath
        Write-Host '[INFO] Fichier .env cree depuis .env.example.' -ForegroundColor Yellow
        Write-Host '       Ouvre .env, colle tes cles Supabase, puis relance ADMIN_CONFIGURER_CLES.bat.' -ForegroundColor Yellow
    } else {
        Write-Host '[ERREUR] Fichier .env introuvable.' -ForegroundColor Red
    }
    exit 1
}

$vars = @{}
foreach ($rawLine in (Get-Content -Path $envPath -Encoding UTF8)) {
    $line = $rawLine.Trim()
    if ([string]::IsNullOrWhiteSpace($line) -or $line.StartsWith('#') -or (-not $line.Contains('='))) {
        continue
    }
    $idx = $line.IndexOf('=')
    $k = $line.Substring(0, $idx).Trim()
    $v = $line.Substring($idx + 1).Trim().Trim('"').Trim("'")
    $vars[$k] = $v
}

$url = ''
if ($vars.ContainsKey('MAWA_SUPABASE_URL')) {
    $url = ($vars['MAWA_SUPABASE_URL'] -replace '/+$', '')
}
$key = ''
if ($vars.ContainsKey('MAWA_SUPABASE_PUBLISHABLE_KEY')) {
    $key = $vars['MAWA_SUPABASE_PUBLISHABLE_KEY'].Trim()
}

if ([string]::IsNullOrWhiteSpace($url) -or (-not $url.StartsWith('https://')) -or $url.Contains('VOTRE_PROJET')) {
    Write-Host '[ERREUR] MAWA_SUPABASE_URL invalide dans .env (doit commencer par https://xxx.supabase.co).' -ForegroundColor Red
    exit 1
}

if ([string]::IsNullOrWhiteSpace($key) -or $key.Length -lt 16 -or $key.Contains('VOTRE_CLE')) {
    Write-Host '[ERREUR] MAWA_SUPABASE_PUBLISHABLE_KEY manquante ou invalide dans .env.' -ForegroundColor Red
    exit 1
}

$lowKey = $key.ToLowerInvariant()
if ($lowKey.StartsWith('sb_secret_') -or $lowKey.Contains('service_role')) {
    Write-Host '[SECURITE BLOQUEE] N''utilise JAMAIS une cle service_role ou sb_secret_ dans MAWA_SUPABASE_PUBLISHABLE_KEY !' -ForegroundColor Red
    exit 1
}

$parts = $key.Split('.')
if ($parts.Length -eq 3 -and $parts[0].StartsWith('eyJ')) {
    try {
        $b64 = $parts[1].Replace('-', '+').Replace('_', '/')
        while (($b64.Length % 4) -ne 0) { $b64 += '=' }
        $payload = [System.Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($b64)).ToLowerInvariant()
        if ($payload.Contains('service_role')) {
            Write-Host '[SECURITE BLOQUEE] Cle JWT service_role detectee ! Refusee pour le client de jeu.' -ForegroundColor Red
            exit 1
        }
    } catch {
        # Non-JWT or non-standard base64 segment
    }
}

New-Item -ItemType Directory -Force -Path $outDir | Out-Null
$cfgObj = [ordered]@{
    url             = $url
    publishable_key = $key
}
if ($vars.ContainsKey('MAWA_WEB_URL')) {
    $webUrl = $vars['MAWA_WEB_URL'].Trim()
    if ($webUrl.StartsWith('https://')) {
        if (-not $webUrl.EndsWith('/')) { $webUrl = $webUrl + '/' }
        $cfgObj['web_url'] = $webUrl
    }
}
$cfgJson = $cfgObj | ConvertTo-Json
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllText($outPath, $cfgJson, $utf8NoBom)

Write-Host ('[OK] config/supabase_config.json genere (cles publiques uniquement) -> ' + $url) -ForegroundColor Green

try {
    $gitExe = Get-Command git -ErrorAction SilentlyContinue
    if ($null -ne $gitExe) {
        Push-Location $rootDir
        $ignored = & git check-ignore .env config/supabase_config.json 2>$null
        Pop-Location
        if ($ignored.Count -ge 2) {
            Write-Host '[OK] Securite Git verifiee : .env et config/supabase_config.json sont strictement ignores par Git.' -ForegroundColor Green
        } else {
            Write-Host '[AVERTISSEMENT] Verifie .gitignore : .env et config/supabase_config.json doivent rester ignores !' -ForegroundColor Yellow
        }
    }
} catch {
    # Ignore git check errors if git is unavailable
}

try {
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    $resp = Invoke-WebRequest -Uri ($url + '/auth/v1/settings') -Headers @{ apikey = $key } -TimeoutSec 15 -UseBasicParsing
    Write-Host ('[OK] Serveur Supabase en ligne joignable (HTTP ' + $resp.StatusCode + ') !') -ForegroundColor Green
    Write-Host '[PRET] Les joueurs peuvent creer leurs comptes et jouer en ligne sans aucune configuration.' -ForegroundColor Cyan
} catch {
    Write-Host ('[AVERTISSEMENT] Impossible de joindre Supabase pour le moment : ' + $_.Exception.Message) -ForegroundColor Yellow
}
exit 0
