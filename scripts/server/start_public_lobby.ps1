param(
    [switch]$StopOnly,
    [string]$ReadyFile = "",
    [switch]$Trace
)

$ErrorActionPreference = "Stop"

$RepoRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ServerExeCandidates = @(
    (Join-Path $RepoRoot ".exports\server\OtherGodsServer.exe"),
    (Join-Path $RepoRoot ".exports\server\ClaudeOtherGodsServer.exe")
)
$ServerExe = $ServerExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
if (-not $ServerExe) {
    $ServerExe = $ServerExeCandidates[0]
}
$LobbyHost = "63.33.96.156"
$LobbyPort = 22345
$MatchPort = 12345

function Stop-LobbyListener {
    param(
        [int]$Port
    )

    $endpoints = Get-NetUDPEndpoint -LocalPort $Port -ErrorAction SilentlyContinue
    if (-not $endpoints) {
        return $false
    }

    $pids = @($endpoints | Select-Object -ExpandProperty OwningProcess -Unique)
    foreach ($processId in $pids) {
        try {
            Stop-Process -Id $processId -Force -ErrorAction Stop
        } catch {
            Write-Warning "Could not stop process $processId listening on UDP ${Port}: $($_.Exception.Message)"
        }
    }

    Start-Sleep -Seconds 1
    return $true
}

$stoppedExisting = Stop-LobbyListener -Port $LobbyPort
if ($StopOnly) {
    if ($stoppedExisting) {
        Write-Host "Stopped public lobby server listener on UDP ${LobbyPort}"
    } else {
        Write-Host "No public lobby server listener found on UDP ${LobbyPort}"
    }
    return
}

if (-not (Test-Path -LiteralPath $ServerExe)) {
    throw "Server executable not found at $ServerExe"
}

# Keep the lobby's own stdout/stderr. Without --log-file the only copy of a
# crash (including the engine FATAL line) lived in the transient console window
# of the Start-Process child and was lost when the process aborted. The crash
# handler's native backtrace goes straight to stderr, so that stream is
# redirected to its own file as well.
$LobbyLogDir = Join-Path (Split-Path -Parent $ServerExe) "server_runtime\logs"
New-Item -ItemType Directory -Force -Path $LobbyLogDir | Out-Null
$LobbyLogFile = Join-Path $LobbyLogDir "public_lobby.log"
$LobbyErrorFile = Join-Path $LobbyLogDir "public_lobby.stderr.log"
$LobbyTraceFile = Join-Path $LobbyLogDir "public_lobby.trace.log"
foreach ($existingLog in @($LobbyLogFile, $LobbyErrorFile)) {
    if (Test-Path -LiteralPath $existingLog) {
        Copy-Item -LiteralPath $existingLog -Destination "$existingLog.previous" -Force
    }
}

$Arguments = @(
    "--headless"
    "--log-file"
    $LobbyLogFile
    "--"
    "server_mode=lobby"
    "lobby_host=$LobbyHost"
    "lobby_port=$LobbyPort"
    "match_port=$MatchPort"
)
if ($ReadyFile.Trim()) {
    $Arguments += "ready_file=$ReadyFile"
}
if ($Trace) {
    $Arguments += "trace_file=$LobbyTraceFile"
}

Start-Process -FilePath $ServerExe -ArgumentList $Arguments -WorkingDirectory $RepoRoot `
    -RedirectStandardError $LobbyErrorFile
Write-Host "Started public lobby server at $LobbyHost`:$LobbyPort"
Write-Host " - log:    $LobbyLogFile"
Write-Host " - stderr: $LobbyErrorFile"
