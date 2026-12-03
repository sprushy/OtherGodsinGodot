param(
    [int]$LifecycleMutexWaitSeconds = 0
)

$ErrorActionPreference = "Stop"
if ($LifecycleMutexWaitSeconds -lt 0) {
    throw "LifecycleMutexWaitSeconds must be 0 or greater."
}

$Root = "C:\OtherGodsServer"
$PreferredExe = Join-Path $Root "OtherGodsServer.exe"
$LegacyExe = Join-Path $Root "ClaudeOtherGodsServer.exe"
$StartupScript = Join-Path $Root "start_server.ps1"
$Exe  = if (Test-Path -LiteralPath $PreferredExe) { $PreferredExe } elseif (Test-Path -LiteralPath $LegacyExe) { $LegacyExe } else { $PreferredExe }
$Zip  = Join-Path $Root "OtherGodsServer-windows.zip"
$VersionFile = Join-Path $Root "release_version.txt"
$Log  = Join-Path $Root "updater.log"
$LifecycleMutexName = "Global\OtherGodsServerLifecycle"

function Write-Log($m) {
    Add-Content -LiteralPath $Log -Value ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m)
}

function Ensure-ServerRunning {
    if (-not (Test-Path -LiteralPath $StartupScript)) {
        throw "Startup script not found at $StartupScript"
    }
    & $StartupScript -SkipMutex
}

function Normalize-Version {
    param(
        [string]$Value
    )

    $normalized = $Value.Trim()
    if (-not $normalized) {
        return ""
    }
    if ($normalized.StartsWith("refs/tags/")) {
        $normalized = $normalized.Substring(10)
    }
    if ($normalized -notmatch '^[vV]' -and $normalized -match '^\d+(\.\d+)*$') {
        $normalized = "v$normalized"
    }
    return $normalized.ToLowerInvariant()
}

function Get-VersionParts {
    param(
        [string]$Version
    )

    $normalized = Normalize-Version $Version
    if (-not $normalized) {
        return @()
    }

    if ($normalized.StartsWith("v")) {
        $normalized = $normalized.Substring(1)
    }

    $segments = $normalized.Split('.', [System.StringSplitOptions]::RemoveEmptyEntries)
    $parts = @()
    foreach ($segment in $segments) {
        if ($segment -notmatch '^\d+$') {
            return @()
        }
        $parts += [int]$segment
    }
    return $parts
}

function Compare-Version {
    param(
        [string]$Left,
        [string]$Right
    )

    $leftParts = Get-VersionParts $Left
    $rightParts = Get-VersionParts $Right
    $maxCount = [Math]::Max($leftParts.Count, $rightParts.Count)
    for ($index = 0; $index -lt $maxCount; $index++) {
        $leftValue = if ($index -lt $leftParts.Count) { $leftParts[$index] } else { 0 }
        $rightValue = if ($index -lt $rightParts.Count) { $rightParts[$index] } else { 0 }
        if ($leftValue -lt $rightValue) {
            return -1
        }
        if ($leftValue -gt $rightValue) {
            return 1
        }
    }
    return 0
}

function Get-Current-Version {
    if (Test-Path -LiteralPath $VersionFile) {
        return Normalize-Version ((Get-Content -LiteralPath $VersionFile -Raw).Trim())
    }

    if (Test-Path -LiteralPath $Exe) {
        $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($Exe)
        if ($versionInfo.ProductVersion) {
            return Normalize-Version $versionInfo.ProductVersion
        }
        if ($versionInfo.FileVersion) {
            return Normalize-Version $versionInfo.FileVersion
        }
    }

    return ""
}

$mutex = New-Object System.Threading.Mutex($false, $LifecycleMutexName)
$acquiredMutex = $false
try {
    try {
        if ($LifecycleMutexWaitSeconds -gt 0) {
            Write-Log "Update: waiting for lifecycle mutex for up to $LifecycleMutexWaitSeconds seconds."
            $acquiredMutex = $mutex.WaitOne([TimeSpan]::FromSeconds($LifecycleMutexWaitSeconds))
        } else {
            $acquiredMutex = $mutex.WaitOne(0)
        }
    } catch [System.Threading.AbandonedMutexException] {
        $acquiredMutex = $true
    }
    if (-not $acquiredMutex) {
        if ($LifecycleMutexWaitSeconds -gt 0) {
            Write-Log "Update: skipped because another lifecycle action is still running after waiting $LifecycleMutexWaitSeconds seconds."
        } else {
            Write-Log "Update: skipped because another lifecycle action is already running."
        }
        return
    }

    $headers = @{ "User-Agent" = "OtherGodsUpdater" }
    $release = Invoke-RestMethod -Headers $headers -Uri "https://api.github.com/repos/sprushy/OtherGodsinGodot/releases/latest"
    $latest = Normalize-Version ([string]$release.tag_name)
    if (-not $latest) {
        throw "Latest release did not include a usable tag name."
    }
    $asset = $null
    foreach ($assetNameCandidate in @("OtherGodsServer-windows.zip", "ClaudeOtherGodsServer-windows.zip")) {
        $asset = @($release.assets) | Where-Object { $_.name -eq $assetNameCandidate } | Select-Object -First 1
        if ($null -ne $asset) {
            break
        }
    }
    if ($null -eq $asset) { throw "No compatible Windows server asset found in the latest release." }

    $current = Get-Current-Version
    Write-Log "Update: current='$current' latest='$latest'"

    if ($current -and (Compare-Version $current $latest) -ge 0) {
        Write-Log "Already on $current. Verifying server health."
        Ensure-ServerRunning
        return
    }

    Write-Log "Updating from '$current' to '$latest'"

    # Stage the full download and extraction while the current lobby keeps
    # serving players. The process is only stopped for the final file swap,
    # so downtime is the copy + restart instead of the whole download.
    $stagingDir = Join-Path $Root ("update_staging_" + [guid]::NewGuid().ToString("N"))
    $stagingZip = Join-Path $stagingDir "OtherGodsServer-windows.zip"
    $stagingExtract = Join-Path $stagingDir "expanded"
    Remove-Item -LiteralPath $Zip -Force -ErrorAction SilentlyContinue
    try {
        $null = New-Item -ItemType Directory -Path $stagingExtract -Force

        $ProgressPreference = 'SilentlyContinue'
        Write-Log "Update: downloading $latest while the current server keeps running."
        Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $stagingZip -UseBasicParsing
        $downloadedMB = [math]::Round((Get-Item -LiteralPath $stagingZip).Length / 1MB)
        Write-Log "Update: download complete (${downloadedMB} MB)."

        Expand-Archive -LiteralPath $stagingZip -DestinationPath $stagingExtract -Force
        Write-Log "Update: release staged; stopping server for the file swap."

        Stop-Process -Name OtherGodsServer -Force -ErrorAction SilentlyContinue
        Stop-Process -Name OtherGodsServer_console -Force -ErrorAction SilentlyContinue
        Stop-Process -Name ClaudeOtherGodsServer -Force -ErrorAction SilentlyContinue
        Stop-Process -Name ClaudeOtherGodsServer_console -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2

        $copyAttempts = 3
        for ($attempt = 1; $attempt -le $copyAttempts; $attempt++) {
            try {
                Copy-Item -Path (Join-Path $stagingExtract '*') -Destination $Root -Recurse -Force
                break
            } catch {
                if ($attempt -eq $copyAttempts) { throw }
                Write-Log "Update: staged files still locked, retrying in 2s (attempt $attempt of $copyAttempts)."
                Start-Sleep -Seconds 2
            }
        }
    } finally {
        Remove-Item -LiteralPath $stagingDir -Recurse -Force -ErrorAction SilentlyContinue
    }
    if ((Test-Path -LiteralPath $LegacyExe) -and -not (Test-Path -LiteralPath $PreferredExe)) {
        Move-Item -LiteralPath $LegacyExe -Destination $PreferredExe -Force
    }
    $LegacyConsole = Join-Path $Root "ClaudeOtherGodsServer_console.exe"
    $PreferredConsole = Join-Path $Root "OtherGodsServer_console.exe"
    if ((Test-Path -LiteralPath $LegacyConsole) -and -not (Test-Path -LiteralPath $PreferredConsole)) {
        Move-Item -LiteralPath $LegacyConsole -Destination $PreferredConsole -Force
    }
    $LegacyPck = Join-Path $Root "ClaudeOtherGodsServer.pck"
    $PreferredPck = Join-Path $Root "OtherGodsServer.pck"
    if ((Test-Path -LiteralPath $LegacyPck) -and -not (Test-Path -LiteralPath $PreferredPck)) {
        Move-Item -LiteralPath $LegacyPck -Destination $PreferredPck -Force
    }
    $Exe = if (Test-Path -LiteralPath $PreferredExe) { $PreferredExe } elseif (Test-Path -LiteralPath $LegacyExe) { $LegacyExe } else { $PreferredExe }
    if ((Test-Path -LiteralPath $LegacyExe) -and $Exe -eq $PreferredExe) {
        Remove-Item -LiteralPath $LegacyExe -Force -ErrorAction SilentlyContinue
    }
    if ((Test-Path -LiteralPath $LegacyPck) -and (Test-Path -LiteralPath (Join-Path $Root "OtherGodsServer.pck"))) {
        Remove-Item -LiteralPath $LegacyPck -Force -ErrorAction SilentlyContinue
    }
    # Record the installed version before waiting on the restart: a slow or
    # failed server start must not make the next updater run re-download the
    # whole release archive. The startup watchdog keeps retrying the restart.
    Set-Content -LiteralPath $VersionFile -Value $latest -NoNewline
    Write-Log "Update: installed $latest; restarting."
    Ensure-ServerRunning
    Write-Log "Updated to $latest and restarted."
} catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    throw
} finally {
    if ($acquiredMutex) {
        $mutex.ReleaseMutex() | Out-Null
    }
    $mutex.Dispose()
}
