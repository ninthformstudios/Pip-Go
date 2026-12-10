<#
.SYNOPSIS
  Gets PIP-GO ready to install on your Apple Watch with WatchBridge, then starts WatchBridge.

.DESCRIPTION
  1. Downloads the PIP-GO build and checks its SHA-256. A copy already downloaded and checked is not fetched again.
  2. Checks the Apple Mobile Device Service and whether the iPhone is on the USB cable.
  3. Finds WatchBridge.exe, copies the IPA's path to the clipboard, shows the IPA in Explorer and starts WatchBridge.

  WatchBridge has no command-line mode, so signing in with your Apple Account (2FA) and "sign and install" are done
  in its window. The script prints those steps at the end.

  With -DownloadOnly it only downloads and checks the build and puts an "Install PIP-GO" shortcut on the desktop,
  so the morning install is a double-click.

.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-PIP-GO.ps1 -DownloadOnly
.EXAMPLE
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Install-PIP-GO.ps1
#>
param(
    [string]$Url = "https://raw.githubusercontent.com/ninthformstudios/Pip-Go/da4d8d02d3f9897bde4f0270ec3c2edaf28e61c2/Testing/ci-evidence/apps/PIP-GO-health-unsigned.ipa",
    [string]$Sha256 = "0197BDEF7F34D74CB3F75EC5DA13EED4236635EC5412755AE8970D19CE62BC4B",
    [string]$Version = "0.9.5 (18)",
    [string]$FileName = "PIP-GO-0.9.5-18.ipa",
    [string]$Folder = (Join-Path ([Environment]::GetFolderPath("UserProfile")) "PIP-GO"),
    [string]$WatchBridge = "",
    [switch]$DownloadOnly
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"   # Windows PowerShell downloads far faster without the progress bar
try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch { }
$onWindows = [Environment]::OSVersion.Platform -eq [PlatformID]::Win32NT

function Step([string]$text) { Write-Host ""; Write-Host "== $text" -ForegroundColor Green }
function Ok([string]$text) { Write-Host "   OK  $text" -ForegroundColor Green }
function Warn([string]$text) { Write-Host "   !!  $text" -ForegroundColor Yellow }
function Get-Sha([string]$path) { (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToUpperInvariant() }

$Sha256 = $Sha256.ToUpperInvariant()
New-Item -ItemType Directory -Force -Path $Folder | Out-Null
$ipa = Join-Path $Folder $FileName

# ---- 1. The build -------------------------------------------------------------------------------------------------
Step "1. PIP-GO $Version"
if ((Test-Path -LiteralPath $ipa) -and ((Get-Sha $ipa) -eq $Sha256)) {
    Ok "already downloaded and checked: $ipa"
} else {
    $part = "$ipa.part"
    Write-Host "   Downloading (about 45 MB)..."
    $downloaded = $false
    for ($try = 1; $try -le 3 -and -not $downloaded; $try++) {
        try { Invoke-WebRequest -Uri $Url -OutFile $part -UseBasicParsing; $downloaded = $true }
        catch { Warn "Invoke-WebRequest failed (try $try of 3): $($_.Exception.Message)"; Start-Sleep -Seconds (2 * $try) }
    }
    if (-not $downloaded -and (Get-Command curl.exe -ErrorAction SilentlyContinue)) {
        Write-Host "   Trying Windows' curl.exe instead..."
        & curl.exe -fL --retry 3 -o $part $Url
        if ($LASTEXITCODE -eq 0 -and (Test-Path -LiteralPath $part)) { $downloaded = $true }
        else { Warn "curl.exe failed too (exit $LASTEXITCODE)" }
    }
    if (-not $downloaded) {
        throw "Could not download the build. Check the internet connection, or open this link in a browser, save the file as $ipa and run this again: $Url"
    }
    $got = Get-Sha $part
    if ($got -ne $Sha256) {
        Remove-Item -LiteralPath $part -Force
        throw "SHA-256 does not match. Expected $Sha256, got $got. The file was deleted; nothing was installed."
    }
    Move-Item -LiteralPath $part -Destination $ipa -Force
    Ok "downloaded and checked: $ipa"
}
Write-Host "   SHA-256 $Sha256"

# ---- -DownloadOnly: leave a desktop shortcut for the morning ------------------------------------------------------
if ($DownloadOnly) {
    if ($onWindows -and $PSCommandPath) {
        $self = Join-Path $Folder "Install-PIP-GO.ps1"
        if ($PSCommandPath -ne $self) { Copy-Item -LiteralPath $PSCommandPath -Destination $self -Force }
        try {
            $lnk = Join-Path ([Environment]::GetFolderPath("Desktop")) "Install PIP-GO.lnk"
            $shell = New-Object -ComObject WScript.Shell
            $shortcut = $shell.CreateShortcut($lnk)
            $shortcut.TargetPath = (Get-Process -Id $PID).Path   # the PowerShell running this (powershell.exe or pwsh.exe)
            $shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -NoExit -File `"$self`""
            $shortcut.WorkingDirectory = $Folder
            $shortcut.Description = "Install PIP-GO $Version with WatchBridge"
            $shortcut.Save()
            Ok "desktop shortcut: Install PIP-GO (double-click it in the morning)"
        } catch {
            Warn "could not make the desktop shortcut ($($_.Exception.Message)). In the morning run:"
            Write-Host "       powershell -NoProfile -ExecutionPolicy Bypass -NoExit -File `"$self`""
        }
    }
    Write-Host ""
    Write-Host "Ready. Nothing was installed yet." -ForegroundColor Green
    return
}

if (-not $onWindows) { Warn "Not Windows: the build was downloaded and checked; WatchBridge runs on Windows only."; return }

# ---- 2. USB link to the iPhone ------------------------------------------------------------------------------------
Step "2. iPhone connection"
$services = @(Get-Service -ErrorAction SilentlyContinue | Where-Object { $_.Name -like "*Apple Mobile Device*" -or $_.DisplayName -like "*Apple Mobile Device*" })
if ($services.Count -eq 0) {
    Warn "Apple Mobile Device Service not found. If WatchBridge cannot see the iPhone, install the Apple Devices app"
    Warn "(Microsoft Store) or iTunes from apple.com, then run this again."
} else {
    foreach ($s in $services) {
        if ($s.Status -eq "Running") { Ok "$($s.DisplayName) is running" }
        else {
            try { Start-Service -InputObject $s; Ok "$($s.DisplayName) started" }
            catch { Warn "$($s.DisplayName) is $($s.Status) and needs admin rights to start: run this from an admin PowerShell, or start it in services.msc." }
        }
    }
}
$phone = $null
try { $phone = Get-PnpDevice -PresentOnly -ErrorAction Stop | Where-Object { $_.FriendlyName -like "*iPhone*" -or $_.FriendlyName -like "Apple Mobile Device USB*" } | Select-Object -First 1 } catch { }
if ($phone) { Ok "iPhone on USB: $($phone.FriendlyName)" }
else { Warn "No iPhone on USB yet: plug it in, unlock it and tap Trust if it asks." }

# ---- 3. WatchBridge -----------------------------------------------------------------------------------------------
Step "3. WatchBridge"
if (-not $WatchBridge) {
    Write-Host "   Looking for WatchBridge.exe..."
    $userHome = [Environment]::GetFolderPath("UserProfile")
    $roots = @(
        @{ Path = $Folder; Depth = 4 },
        @{ Path = (Join-Path $userHome "Downloads"); Depth = 4 },
        @{ Path = [Environment]::GetFolderPath("Desktop"); Depth = 4 },
        @{ Path = [Environment]::GetFolderPath("MyDocuments"); Depth = 4 },
        @{ Path = (Join-Path $userHome "OneDrive"); Depth = 4 },
        @{ Path = "C:\Tools"; Depth = 4 },
        @{ Path = $env:ProgramFiles; Depth = 2 }
    )
    $found = foreach ($r in $roots) {
        if ($r.Path -and (Test-Path -LiteralPath $r.Path)) {
            Get-ChildItem -LiteralPath $r.Path -Filter "WatchBridge.exe" -File -Recurse -Depth $r.Depth -ErrorAction SilentlyContinue
        }
    }
    $pick = $found | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($pick) { $WatchBridge = $pick.FullName }
}
if (-not $WatchBridge -or -not (Test-Path -LiteralPath $WatchBridge)) {
    Warn "WatchBridge.exe not found in Downloads, Desktop, Documents, OneDrive, Program Files or $Folder."
    Warn "Get watchbridge-windows.zip from the page that just opened, extract it into $Folder and run this again,"
    Warn "or run this with -WatchBridge `"C:\path\to\WatchBridge.exe`"."
    Start-Process "https://github.com/AdminZachary/WatchBridge/releases/latest"
    return
}
Ok $WatchBridge

$running = @(Get-Process -Name "WatchBridge" -ErrorAction SilentlyContinue)
if ($running.Count -gt 0) {
    $answer = Read-Host "   WatchBridge is already open. A stuck session does not ask the watch to trust again. Close it and start fresh? [Y/n]"
    if ($answer -notmatch "^[nN]") { $running | Stop-Process -Force; Start-Sleep -Seconds 2; Ok "closed the old WatchBridge" }
}

Set-Clipboard -Value $ipa
Ok "IPA path copied to the clipboard"
Start-Process -FilePath "explorer.exe" -ArgumentList "/select,`"$ipa`""
Start-Process -FilePath $WatchBridge -WorkingDirectory (Split-Path -Parent $WatchBridge)
Ok "WatchBridge started (if SmartScreen asks: More info > Run anyway)"

# ---- 4. What is left: the steps in WatchBridge's window ------------------------------------------------------------
Step "4. In WatchBridge"
Write-Host "   1. iPhone on the cable and unlocked. Watch on your wrist, unlocked, screen awake."
Write-Host "   2. Pair, and confirm Trust on the watch (and on the iPhone if it asks)."
Write-Host "   3. Sign in with your signing Apple Account and enter the 2FA code."
Write-Host "   4. Pick the IPA: in the file box press Ctrl+V (the path is on the clipboard), then Enter."
Write-Host "        $ipa"
Write-Host "   5. Sign and install. Keep the cable in until it says the watch install finished."
Step "5. Then on the watch"
Write-Host "   Long-press the face > Edit > Complications: remove PIP-GO, then add it again,"
Write-Host "   so the face draws the new sprites instead of an old copy."
Write-Host "   If the sprites still do not show, take a photo of the face."
Write-Host ""
Write-Host "   If the watch never asks to trust: close WatchBridge, run this again (it restarts it), Pair again."
Write-Host "   If the iPhone says the developer is not trusted: Settings > General > VPN & Device Management > Trust."
