$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repoUrl = "https://raw.githubusercontent.com/devg0dceo-commits/opensteam-auto-install/main"

$uniqueSeed = [System.Environment]::TickCount
$cacheBuster = "$(Get-Random -Minimum 100000 -Maximum 999999)_$uniqueSeed"

Write-Host " [*] Fetching latest version info..." -ForegroundColor Cyan
$cloudVersionUrl = "$repoUrl/version.txt?v=$cacheBuster"
try {
    $latestVersion = (Invoke-WebRequest -Uri $cloudVersionUrl -UseBasicParsing).Content.Trim()
} catch {
    Write-Host " [X] Failed to fetch version info. Please check your internet connection." -ForegroundColor Red
    Read-Host " Press Enter to exit..."
    Exit
}

Write-Host " [*] [Reinstall Mode] Forcing reinstallation..." -ForegroundColor Yellow
Write-Host " [*] Fetching the latest installer script..." -ForegroundColor Cyan

$scriptUrl = "$repoUrl/install.ps1?v=$cacheBuster"

try {
    $scriptContent = (Invoke-WebRequest -Uri $scriptUrl -UseBasicParsing).Content
    Write-Host " [OK] Script fetched successfully. Executing..." -ForegroundColor Green
    Start-Sleep -Seconds 1

    Invoke-Expression $scriptContent
}
catch {
    Write-Host " [X] Failed to download or execute the installer script." -ForegroundColor Red
    Write-Host " Error details: $_" -ForegroundColor DarkRed
    Read-Host " Press Enter to exit..."
}
