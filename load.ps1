$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repoUrl = "https://raw.githubusercontent.com/devg0dceo-commits/opensteam-auto-install/main"

$uniqueSeed = [System.Environment]::TickCount
$cacheBuster = "$(Get-Random -Minimum 100000 -Maximum 999999)_$uniqueSeed"

Write-Host " [*] Checking for updates (Realtime Fetch)..." -ForegroundColor Cyan

$cloudVersionUrl = "$repoUrl/version.txt?v=$cacheBuster"
try {
    $latestVersion = (Invoke-WebRequest -Uri $cloudVersionUrl -UseBasicParsing).Content.Trim()
} catch {
    Write-Host " [X] Failed to check for updates. Please check your internet connection." -ForegroundColor Red
    Read-Host " Press Enter to exit..."
    Exit
}

$steamPath = $null
$regPaths = @("HKCU:\Software\Valve\Steam", "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam", "HKLM:\SOFTWARE\Valve\Steam")
foreach ($regPath in $regPaths) {
    if (Test-Path $regPath) {
        $val = Get-ItemProperty -Path $regPath -Name "SteamPath" -ErrorAction SilentlyContinue
        if ($val) { $steamPath = $val.SteamPath; break }
    }
}

$currentVersion = "0.0.0"
if ($steamPath) {
    $localVersionFile = Join-Path $steamPath "versions_opensteam.txt"
    if (Test-Path $localVersionFile) {
        $currentVersion = (Get-Content -Path $localVersionFile).Trim()
    }
}

if ($currentVersion -eq $latestVersion) {
    Write-Host " [OK] You are already using the latest version ($currentVersion)." -ForegroundColor Green
    Start-Sleep -Seconds 2
    Exit
}

Write-Host " [*] New version found! Latest: $latestVersion (Current: $currentVersion)" -ForegroundColor Yellow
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