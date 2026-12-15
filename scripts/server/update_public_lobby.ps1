param(
    [switch]$Force,
    [string]$ReleaseTag = "",
    [string]$RepoOwner = "sprushy",
    [string]$RepoName = "OtherGodsinGodot",
    [string]$AssetName = "OtherGodsServer-windows.zip",
    [int]$MaintenanceEtaSeconds = 180
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ServerDir = Join-Path $RepoRoot ".exports\server"
$PreferredServerExeName = "OtherGodsServer.exe"
$LegacyServerExeNames = @("ClaudeOtherGodsServer.exe")
$PreferredAssetNames = @($AssetName, "ClaudeOtherGodsServer-windows.zip")
$ServerExe = Join-Path $ServerDir $PreferredServerExeName
$LegacyServerExePaths = @()
foreach ($legacyName in $LegacyServerExeNames) {
    $LegacyServerExePaths += Join-Path $ServerDir $legacyName
}
$VersionFile = Join-Path $ServerDir "release_version.txt"
$StartScript = Join-Path $PSScriptRoot "start_public_lobby.ps1"
$LogDir = Join-Path $RepoRoot "scripts\tmp"
$LogFile = Join-Path $LogDir "public_lobby_updater.log"
$ServerRuntimeDir = Join-Path $ServerDir "server_runtime"
$ServerDataDir = Join-Path $ServerRuntimeDir "server_data"
$MaintenanceFile = Join-Path $ServerDataDir "maintenance_state.json"
$ReleaseApiUrl = if ($ReleaseTag.Trim()) {
    "https://api.github.com/repos/$RepoOwner/$RepoName/releases/tags/$ReleaseTag"
} else {
    "https://api.github.com/repos/$RepoOwner/$RepoName/releases/latest"
}

New-Item -ItemType Directory -Force -Path $ServerDir | Out-Null
New-Item -ItemType Directory -Force -Path $LogDir | Out-Null

function Write-Log {
    param(
        [string]$Message
    )

    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    $line = "$timestamp $Message"
    Add-Content -LiteralPath $LogFile -Value $line
    Write-Host $line
}

function Write-MaintenanceActive {
    param(
        [string]$Reason = "Server update",
        [int]$EtaSeconds = 180
    )

    New-Item -ItemType Directory -Force -Path $ServerDataDir | Out-Null
    $state = [ordered]@{
        active = $true
        reason = $Reason
        began_unix = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        eta_seconds = [Math]::Max(0, $EtaSeconds)
    }
    $json = $state | ConvertTo-Json -Compress
    $tmp = "$MaintenanceFile.tmp"
    [System.IO.File]::WriteAllText($tmp, $json, [System.Text.UTF8Encoding]::new($false))
    Move-Item -LiteralPath $tmp -Destination $MaintenanceFile -Force
    Write-Log "Wrote active maintenance notice to $MaintenanceFile (eta=${EtaSeconds}s)"
}

function Write-MaintenanceEnded {
    $state = [ordered]@{}
    if (Test-Path -LiteralPath $MaintenanceFile) {
        try {
            $loaded = Get-Content -LiteralPath $MaintenanceFile -Raw | ConvertFrom-Json
            foreach ($prop in $loaded.PSObject.Properties) {
                $state[$prop.Name] = $prop.Value
            }
        } catch {
            Write-Log "Could not read existing maintenance state; writing a fresh tombstone: $($_.Exception.Message)"
        }
    }
    $state["active"] = $false
    $state["ended_unix"] = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
    if (-not $state.Contains("reason")) { $state["reason"] = "Server update" }
    if (-not $state.Contains("began_unix")) { $state["began_unix"] = [int][DateTimeOffset]::UtcNow.ToUnixTimeSeconds() }
    if (-not $state.Contains("eta_seconds")) { $state["eta_seconds"] = [Math]::Max(0, $MaintenanceEtaSeconds) }
    # Retry a failed write, replacement, or read-back. The lobby pauses
    # seek creation and self-play until the notice clears or expires.
    $json = [pscustomobject]$state | ConvertTo-Json -Compress
    $tmp = "$MaintenanceFile.tmp"
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            New-Item -ItemType Directory -Force -Path $ServerDataDir | Out-Null
            [System.IO.File]::WriteAllText($tmp, $json, [System.Text.UTF8Encoding]::new($false))
            Move-Item -LiteralPath $tmp -Destination $MaintenanceFile -Force
            $verified = Get-Content -LiteralPath $MaintenanceFile -Raw | ConvertFrom-Json
            if ($verified.active -is [bool] -and -not $verified.active) {
                Write-Log "Wrote maintenance ended tombstone to $MaintenanceFile"
                return
            }
            Write-Log "Maintenance read-back did not confirm an ended notice (attempt $attempt of 3)."
        } catch {
            Write-Log "Could not write or verify the maintenance notice (attempt $attempt of 3): $($_.Exception.Message)"
        }
        if ($attempt -lt 3) { Start-Sleep -Milliseconds 500 }
    }
    Write-Log "WARNING: could not verify an ended maintenance notice after 3 attempts. An active notice pauses seeks and bot self-play until it clears or expires."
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

function Get-Existing-ServerExePath {
    $candidates = @($ServerExe) + $LegacyServerExePaths
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate) {
            return $candidate
        }
    }
    return ""
}

function Get-Current-Version {
    if (Test-Path -LiteralPath $VersionFile) {
        return Normalize-Version ((Get-Content -LiteralPath $VersionFile -Raw).Trim())
    }

    $existingServerExe = Get-Existing-ServerExePath
    if ($existingServerExe) {
        $versionInfo = [System.Diagnostics.FileVersionInfo]::GetVersionInfo($existingServerExe)
        if ($versionInfo.ProductVersion) {
            return Normalize-Version $versionInfo.ProductVersion
        }
        if ($versionInfo.FileVersion) {
            return Normalize-Version $versionInfo.FileVersion
        }
    }

    return ""
}

function Get-Sha256FromText {
    param(
        [string]$Text
    )

    if (-not $Text) {
        return ""
    }

    $match = [regex]::Match($Text, '(?i)(?:sha256:)?([a-f0-9]{64})')
    if (-not $match.Success) {
        return ""
    }

    return $match.Groups[1].Value.ToLowerInvariant()
}

function Get-ReleaseAssetSha256 {
    param(
        [object]$Release,
        [object]$Asset,
        [hashtable]$Headers,
        [string]$TempRoot
    )

    $digestHash = Get-Sha256FromText ([string]$Asset.digest)
    if ($digestHash) {
        return $digestHash
    }

    $checksumAssetName = "$($Asset.name).sha256"
    $checksumAsset = @($Release.assets) |
        Where-Object { $_.name -eq $checksumAssetName } |
        Select-Object -First 1
    if ($null -eq $checksumAsset) {
        throw "Release asset $($Asset.name) did not include a GitHub digest or sibling $checksumAssetName checksum."
    }

    $checksumPath = Join-Path $TempRoot $checksumAsset.name
    Write-Log "Downloading checksum $($checksumAsset.browser_download_url)"
    Invoke-WebRequest -Headers $Headers -Uri $checksumAsset.browser_download_url -OutFile $checksumPath
    $checksumText = Get-Content -LiteralPath $checksumPath -Raw
    $checksumHash = Get-Sha256FromText $checksumText
    if (-not $checksumHash) {
        throw "Checksum asset $checksumAssetName did not contain a SHA-256 hash."
    }

    return $checksumHash
}

function Assert-FileSha256 {
    param(
        [string]$Path,
        [string]$ExpectedSha256,
        [string]$Label
    )

    if (-not $ExpectedSha256 -or $ExpectedSha256 -notmatch '^[a-f0-9]{64}$') {
        throw "Missing expected SHA-256 for $Label."
    }

    $actualSha256 = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualSha256 -ne $ExpectedSha256) {
        throw "$Label failed SHA-256 verification. Expected $ExpectedSha256 but got $actualSha256."
    }

    Write-Log "$Label SHA-256 verified: $actualSha256"
}

$mutex = New-Object System.Threading.Mutex($false, "Global\OtherGodsPublicLobbyUpdater")
$acquiredMutex = $false
try {
    $acquiredMutex = $mutex.WaitOne(0)
} catch [System.Threading.AbandonedMutexException] {
    # Previous run was killed without releasing; we now own it.
    $acquiredMutex = $true
}
if (-not $acquiredMutex) {
    Write-Log "Another updater instance is already running."
    return
}

$tempRoot = $null
$maintenanceActive = $false
try {
    $headers = @{
        "User-Agent" = "OtherGodsPublicLobbyUpdater"
        "Accept" = "application/vnd.github+json"
    }

    Write-Log "Checking $ReleaseApiUrl"
    $release = Invoke-RestMethod -Headers $headers -Uri $ReleaseApiUrl
    $latestVersion = Normalize-Version ([string]$release.tag_name)
    if (-not $latestVersion) {
        throw "Release response did not include a usable tag name."
    }

    $currentVersion = Get-Current-Version
    if (-not $Force -and $currentVersion) {
        $comparison = Compare-Version $currentVersion $latestVersion
        if ($comparison -ge 0) {
            Write-Log "Already on $currentVersion. No update needed."
            return
        }
    }

    $asset = $null
    foreach ($assetNameCandidate in $PreferredAssetNames) {
        $asset = @($release.assets) | Where-Object { $_.name -eq $assetNameCandidate } | Select-Object -First 1
        if ($null -ne $asset) {
            break
        }
    }
    if ($null -eq $asset) {
        throw "Release $latestVersion does not contain a supported Windows server asset."
    }

    $tempRoot = Join-Path $env:TEMP ("OtherGodsServerUpdate-" + [guid]::NewGuid().ToString("N"))
    $zipPath = Join-Path $tempRoot $asset.name
    $extractDir = Join-Path $tempRoot "expanded"
    New-Item -ItemType Directory -Force -Path $tempRoot | Out-Null
    New-Item -ItemType Directory -Force -Path $extractDir | Out-Null

    $expectedZipSha256 = Get-ReleaseAssetSha256 -Release $release -Asset $asset -Headers $headers -TempRoot $tempRoot
    Write-Log "Downloading $($asset.browser_download_url)"
    Invoke-WebRequest -Headers $headers -Uri $asset.browser_download_url -OutFile $zipPath
    Assert-FileSha256 -Path $zipPath -ExpectedSha256 $expectedZipSha256 -Label $asset.name
    Expand-Archive -LiteralPath $zipPath -DestinationPath $extractDir -Force

    $downloadedExe = Get-ChildItem -LiteralPath $extractDir -Recurse -File |
        Where-Object { $_.Name -in @("OtherGodsServer.exe", "ClaudeOtherGodsServer.exe") } |
        Select-Object -ExpandProperty FullName -First 1
    if (-not $downloadedExe) {
        throw "Downloaded archive did not contain a supported server executable."
    }

    $downloadedExeDir = Split-Path -Parent $downloadedExe
    $downloadedExeName = Split-Path -Leaf $downloadedExe
    if ($downloadedExeName -ne $PreferredServerExeName) {
        $renamedExePath = Join-Path $downloadedExeDir $PreferredServerExeName
        Move-Item -LiteralPath $downloadedExe -Destination $renamedExePath -Force
        $downloadedExe = $renamedExePath
    }

    $legacyDownloadedPck = Join-Path $downloadedExeDir "ClaudeOtherGodsServer.pck"
    $preferredDownloadedPck = Join-Path $downloadedExeDir "OtherGodsServer.pck"
    if ((Test-Path -LiteralPath $legacyDownloadedPck) -and -not (Test-Path -LiteralPath $preferredDownloadedPck)) {
        Move-Item -LiteralPath $legacyDownloadedPck -Destination $preferredDownloadedPck -Force
    }

    $legacyDownloadedConsole = Join-Path $downloadedExeDir "ClaudeOtherGodsServer_console.exe"
    $preferredDownloadedConsole = Join-Path $downloadedExeDir "OtherGodsServer_console.exe"
    if ((Test-Path -LiteralPath $legacyDownloadedConsole) -and -not (Test-Path -LiteralPath $preferredDownloadedConsole)) {
        Move-Item -LiteralPath $legacyDownloadedConsole -Destination $preferredDownloadedConsole -Force
    }

    $maintenanceActive = $false
    try {
        Write-Log "Announcing server maintenance window"
        Write-MaintenanceActive -Reason "Server update" -EtaSeconds $MaintenanceEtaSeconds
        $maintenanceActive = $true
        # Give the lobby and match servers time to observe the maintenance file,
        # broadcast notices, pause matches, and snapshot live lobby state.
        Start-Sleep -Seconds 5
    } catch {
        Write-Log "Could not write maintenance notice: $($_.Exception.Message)"
    }

    Write-Log "Stopping current public lobby server"
    & $StartScript -StopOnly

    Write-Log "Installing server build $latestVersion"
    $knownLockedNames = @(
        "OtherGodsServer.exe",
        "OtherGodsServer_console.exe",
        "OtherGodsServer.pck",
        "ClaudeOtherGodsServer.exe",
        "ClaudeOtherGodsServer_console.exe",
        "ClaudeOtherGodsServer.pck"
    )
    foreach ($name in $knownLockedNames) {
        $dest = Join-Path $ServerDir $name
        if (Test-Path -LiteralPath $dest) {
            $aside = "$dest.old"
            Remove-Item -LiteralPath $aside -Force -ErrorAction SilentlyContinue
            try {
                Move-Item -LiteralPath $dest -Destination $aside -Force -ErrorAction Stop
            } catch {
                Write-Log "Could not move locked file aside: $dest ($($_.Exception.Message))"
            }
        }
    }
    $maxAttempts = 5
    for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
        try {
            Copy-Item -Path (Join-Path $downloadedExeDir "*") -Destination $ServerDir -Recurse -Force
            break
        } catch {
            if ($attempt -eq $maxAttempts) { throw }
            Write-Log "Build still locked, retrying in 2s (attempt $attempt of $maxAttempts)"
            Start-Sleep -Seconds 2
        }
    }

    foreach ($legacyExePath in $LegacyServerExePaths) {
        if (Test-Path -LiteralPath $legacyExePath) {
            Remove-Item -LiteralPath $legacyExePath -Force -ErrorAction SilentlyContinue
        }
    }
    $legacyPckPath = Join-Path $ServerDir "ClaudeOtherGodsServer.pck"
    if (Test-Path -LiteralPath $legacyPckPath) {
        Remove-Item -LiteralPath $legacyPckPath -Force -ErrorAction SilentlyContinue
    }
    $legacyConsolePath = Join-Path $ServerDir "ClaudeOtherGodsServer_console.exe"
    if (Test-Path -LiteralPath $legacyConsolePath) {
        Remove-Item -LiteralPath $legacyConsolePath -Force -ErrorAction SilentlyContinue
    }

    Set-Content -LiteralPath $VersionFile -Value $latestVersion -NoNewline

    Write-Log "Restarting public lobby server"
    $readyFile = Join-Path $ServerDataDir "lobby_ready.txt"
    Remove-Item -LiteralPath $readyFile -Force -ErrorAction SilentlyContinue
    & $StartScript -ReadyFile $readyFile

    $readyDeadline = (Get-Date).AddSeconds(300)
    while ((Get-Date) -lt $readyDeadline -and -not (Test-Path -LiteralPath $readyFile)) {
        Start-Sleep -Seconds 2
    }
    if (Test-Path -LiteralPath $readyFile) {
        Write-Log "Public lobby server reported ready"
    } else {
        Write-Log "WARNING: public lobby server did not report ready within 5 minutes"
    }

    if ($maintenanceActive) {
        try {
            # Leave the ended tombstone so the replacement lobby can restore live
            # state and adopt paused match runtimes before the file ages out.
            Write-MaintenanceEnded
        } catch {
            Write-Log "Could not write maintenance ended tombstone: $($_.Exception.Message)"
        }
    }

    Write-Log "Updated public lobby server from $currentVersion to $latestVersion"
} catch {
    Write-Log "Update failed: $($_.Exception.Message)"
    if ($maintenanceActive) {
        try {
            Write-Log "Attempting to restart the public lobby server after a failed update"
            $readyFile = Join-Path $ServerDataDir "lobby_ready.txt"
            Remove-Item -LiteralPath $readyFile -Force -ErrorAction SilentlyContinue
            & $StartScript -ReadyFile $readyFile
        } catch {
            Write-Log "Could not restart the public lobby server after failure: $($_.Exception.Message)"
        }
        try {
            Write-MaintenanceEnded
        } catch {
            Write-Log "Could not write maintenance ended tombstone after failure: $($_.Exception.Message)"
        }
    }
    throw
} finally {
    if ($tempRoot -and (Test-Path -LiteralPath $tempRoot)) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force
    }
    if ($acquiredMutex) {
        $mutex.ReleaseMutex() | Out-Null
    }
    $mutex.Dispose()
}
