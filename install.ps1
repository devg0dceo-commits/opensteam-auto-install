# OpenSteam Auto-Installer Script (Clean English & Auto-Elevation)
# Designed to detect Steam directory, handle process termination, manage folders, and install/overwrite necessary DLLs.

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$currentVersion = "1.4.8devg0d"

# Function to apply black theme to the console window
function Apply-BlackTheme {
    try {
        # Force background to Black and foreground to White
        $host.UI.RawUI.BackgroundColor = "Black"
        $host.UI.RawUI.ForegroundColor = "White"
        Clear-Host
    }
    catch {
        # Fallback if host does not support direct color manipulation
    }
}

# Function to display a beautiful console banner
function Show-Banner {
    Apply-BlackTheme
    Write-Host " ===========================================================" -ForegroundColor Cyan
    Write-Host "             DEVg0d OpenSteam-INSTALLER v$currentVersion              " -ForegroundColor Cyan
    Write-Host " ===========================================================" -ForegroundColor Cyan
    Write-Host " Developed by: DEVg0d | Fully Automated Deployment" -ForegroundColor DarkGray
    Write-Host ""
}

# 1. Auto-Detect and Auto-Elevate to Administrator
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Apply-BlackTheme
    Show-Banner
    Write-Host " [*] Administrator privileges required. Attempting auto-elevation..." -ForegroundColor Yellow
    Start-Sleep -Seconds 1

    # Added -NoExit to prevent the new elevated window from closing on error/completion
    $arguments = @("-NoExit", "-NoProfile", "-ExecutionPolicy", "Bypass")
    
    if ($PSCommandPath) {
        # If running from a local script file
        $arguments += @("-File", "`"$PSCommandPath`"")
    } else {
        # Robust extraction of the script content when running in-memory via IEX (irm ... | iex)
        $tempPath = Join-Path $env:TEMP "install_opensteam.ps1"
        
        $scriptContent = $null
        if ($MyInvocation.MyCommand) {
            $scriptContent = $MyInvocation.MyCommand.Definition
            if (-not $scriptContent) {
                $scriptContent = $MyInvocation.MyCommand.ToString()
            }
        }
        if (-not $scriptContent) {
            $scriptContent = $MyInvocation.ScriptSourceCode
        }
        
        if ($scriptContent) {
            Set-Content -Path $tempPath -Value $scriptContent -Encoding UTF8
            $arguments += @("-File", "`"$tempPath`"")
        } else {
            Write-Host " [X] Failed to extract running script. Please run PowerShell as Administrator manually." -ForegroundColor Red
            Read-Host " Press Enter to exit..."
            Exit
        }
    }

    try {
        Start-Process -FilePath "powershell.exe" -ArgumentList $arguments -Verb RunAs
        Exit
    }
    catch {
        Write-Host " [X] Auto-elevation failed. Administrator rights are required." -ForegroundColor Red
        Read-Host " Press Enter to exit..."
        Exit
    }
}

# If running as Admin from the temporary script path, delete the file immediately to leave no trace
if ($PSCommandPath -and $PSCommandPath -like "*install_opensteam.ps1") {
    Remove-Item $PSCommandPath -Force -ErrorAction SilentlyContinue
}

Show-Banner

# 2. Check and terminate Steam process if active (Fully Automated)
Write-Host " [*] Checking Steam process status..." -ForegroundColor Yellow
$steamProcess = Get-Process -Name "steam" -ErrorAction SilentlyContinue
if ($steamProcess) {
    Write-Host " [!] Steam is currently running!" -ForegroundColor Yellow
    Write-Host " [*] Automatically closing Steam to prevent file locking..." -ForegroundColor Cyan
    try {
        Stop-Process -Name "steam" -Force
        Start-Sleep -Seconds 2
        Write-Host " [OK] Steam has been successfully terminated." -ForegroundColor Green
    }
    catch {
        Write-Host " [X] Failed to close Steam automatically. Please close it manually and press Enter." -ForegroundColor Red
        Read-Host
    }
} else {
    Write-Host " [OK] Steam is not running. Ready to proceed." -ForegroundColor Green
}

Write-Host ""

# 3. Locate Steam Installation Directory via Registry
Write-Host " [*] Searching for Steam installation path..." -ForegroundColor Yellow
$steamPath = $null
$regPaths = @(
    "HKCU:\Software\Valve\Steam",
    "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam",
    "HKLM:\SOFTWARE\Valve\Steam"
)

foreach ($regPath in $regPaths) {
    if (Test-Path $regPath) {
        $val = Get-ItemProperty -Path $regPath -Name "SteamPath" -ErrorAction SilentlyContinue
        if ($val) { 
            $steamPath = $val.SteamPath
            break 
        }
        $val = Get-ItemProperty -Path $regPath -Name "InstallPath" -ErrorAction SilentlyContinue
        if ($val) { 
            $steamPath = $val.InstallPath
            break 
        }
    }
}

# Fallback to common directories if registry path is not found
if (-not $steamPath -or -not (Test-Path $steamPath)) {
    $defaultPaths = @(
        "C:\Program Files (x86)\Steam",
        "C:\Program Files\Steam",
        "D:\Steam",
        "D:\Program Files (x86)\Steam"
    )
    foreach ($dp in $defaultPaths) {
        if (Test-Path $dp) {
            $steamPath = $dp
            break
        }
    }
}

# Prompt user if path is still unresolved
if (-not $steamPath -or -not (Test-Path $steamPath)) {
    Write-Host " [X] Steam installation folder could not be found automatically." -ForegroundColor Red
    $steamPath = Read-Host " Please enter your Steam folder path manually (e.g. C:\Program Files (x86)\Steam)"
    if (-not (Test-Path $steamPath)) {
        Write-Host " [X] Invalid path provided. Installation cancelled." -ForegroundColor Red
        Read-Host " Press Enter to exit..."
        exit
    }
}

# Resolve and normalize the directory path
$steamPath = (Resolve-Path $steamPath).Path
Write-Host " [OK] Steam path found: $steamPath" -ForegroundColor Green
Write-Host ""

# 4. Folder and File Management (LUA & stplug-in copy)
Write-Host " [*] Managing Lua & Plugin directory structures..." -ForegroundColor Yellow

$configPath = Join-Path $steamPath "config"
$luaPath = Join-Path $configPath "lua"
$pluginPath = Join-Path $configPath "stplug-in"

# Check if config directory exists (it should, but safety first)
if (-not (Test-Path $configPath)) {
    New-Item -ItemType Directory -Force -Path $configPath | Out-Null
}

# Check and Create 'lua' directory inside 'config' if it doesn't exist
if (-not (Test-Path $luaPath)) {
    Write-Host " -> Creating Lua directory: $luaPath" -ForegroundColor Cyan
    New-Item -ItemType Directory -Force -Path $luaPath | Out-Null
    Write-Host "    [OK] Lua folder created." -ForegroundColor Green
} else {
    Write-Host " -> Lua folder already exists in config." -ForegroundColor Gray
}

# Check and Copy files from 'stplug-in' to 'config/lua' if directory exists
if (Test-Path $pluginPath) {
    Write-Host " -> Found 'stplug-in' directory: $pluginPath" -ForegroundColor Cyan
    Write-Host "    Copying plugin contents to Lua directory..." -ForegroundColor DarkYellow
    try {
        # Copy-Item with recurse and force to overwrite existing files inside the destination
        Copy-Item -Path "$pluginPath\*" -Destination $luaPath -Recurse -Force
        Write-Host "    [OK] Successfully copied all files from stplug-in to config\lua" -ForegroundColor Green
    }
    catch {
        Write-Host "    [X] Failed to copy files from stplug-in directory." -ForegroundColor Red
        Write-Host "    Error details: $_" -ForegroundColor DarkRed
    }
} else {
    Write-Host " -> 'stplug-in' directory was not found in: $pluginPath. Skipping copy process." -ForegroundColor Gray
}

Write-Host ""

# 5. Download and Install DLL Files
$baseUrl = "https://github.com/devg0dceo-commits/opensteam-auto-install/releases/download/$currentVersion"
$dllFiles = @(
    "dwmapi.dll",
    "OpenSteamTool.dll",
    "xinput1_4.dll"
)

Write-Host " [*] Starting DLL download and deployment..." -ForegroundColor Yellow
Write-Host " -----------------------------------------------------------" -ForegroundColor Gray

$failed = $false

foreach ($file in $dllFiles) {
    $downloadUrl = "$baseUrl/$file"
    $targetPath = Join-Path $steamPath $file
    
    Write-Host " -> Downloading: $file" -ForegroundColor Cyan
    
    # State check
    if (Test-Path $targetPath) {
        Write-Host "    [Existing File] Will overwrite and update..." -ForegroundColor DarkYellow
    } else {
        Write-Host "    [New File] Performing fresh installation..." -ForegroundColor Gray
    }

    try {
        # Enforce TLS 1.2 for secure connection with GitHub
        [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
        
        # Download and overwrite
        Invoke-WebRequest -Uri $downloadUrl -OutFile $targetPath -UseBasicParsing
        
        Write-Host "    [OK] Successfully installed $file" -ForegroundColor Green
    }
    catch {
        Write-Host "    [X] Failed to download or save $file" -ForegroundColor Red
        Write-Host "    Error details: $_" -ForegroundColor DarkRed
        $failed = $true
    }
    Write-Host " -----------------------------------------------------------" -ForegroundColor Gray
}

# 6. Finalize Installation
Write-Host ""
if ($failed) {
    Write-Host " ===========================================================" -ForegroundColor Red
    Write-Host "  Installation completed with errors!" -ForegroundColor Red
    Write-Host "  Please check your internet connection or close locked files." -ForegroundColor Yellow
    Write-Host " ===========================================================" -ForegroundColor Red
} else {

    try {
        $versionFilePath = Join-Path $steamPath "versions_opensteam.txt"

        Set-Content -Path $versionFilePath -Value $currentVersion -Encoding UTF8 -Force
        Write-Host " [*] Version log updated successfully: $currentVersion" -ForegroundColor DarkGray
    }
    catch {
        Write-Host " [!] Warning: Could not overwrite version log file." -ForegroundColor Yellow
    }
    # =========================================================================

    Write-Host " ===========================================================" -ForegroundColor Green
    Write-Host "  [SUCCESS] OpenSteam Auto-Installer (v$currentVersion) Completed!" -ForegroundColor Green
    Write-Host "  You can now start Steam and enjoy OpenSteam features." -ForegroundColor Green
    Write-Host " ===========================================================" -ForegroundColor Green
    
    # Sound notification on success
    [Console]::Beep(1000, 300)
    [Console]::Beep(1200, 400)
}

Write-Host ""
Read-Host "Press Enter to close this window..."
