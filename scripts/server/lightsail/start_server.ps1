param(
    [switch]$SkipMutex,
    [string]$Root = "C:\OtherGodsServer"
)

$ErrorActionPreference = "Stop"
$PreferredExe = Join-Path $Root "OtherGodsServer.exe"
$LegacyExe = Join-Path $Root "ClaudeOtherGodsServer.exe"
$PreferredConsoleExe = Join-Path $Root "OtherGodsServer_console.exe"
$LegacyConsoleExe = Join-Path $Root "ClaudeOtherGodsServer_console.exe"
$ExeCandidates = @(
    $PreferredConsoleExe,
    $PreferredExe,
    $LegacyConsoleExe,
    $LegacyExe
)
$Log = Join-Path $Root "updater.log"
$LogDir = Join-Path $Root "logs"
$MaxUpdaterLogBytes = 8MB
$RetainedUpdaterLogs = 2
$ProxySetupScript = Join-Path $Root 'Initialize-WebSocketProxy.ps1'
$LobbyHost = "63.33.96.156"
$LobbyPort = 22345
$MatchPort = 12345
$WebSocketPort = 24443
# Stateless UDP endpoint clients bounce NAT-punch markers off (PunchReflector.gd).
# The reflector falls back through +10 attempts when a port is taken.
$PunchReflectorBasePort = 22346
$PunchReflectorPortAttempts = 10
$NetworkConfigPath = Join-Path $Root "network.json"

function Load-NetworkConfig {
    if (-not (Test-Path -LiteralPath $NetworkConfigPath)) {
        return
    }
    $networkConfig = Get-Content -LiteralPath $NetworkConfigPath -Raw | ConvertFrom-Json
    $publicWebSocketUrl = [string]$networkConfig.public_websocket_url
    if ($publicWebSocketUrl -notmatch '^wss://[^/@?#\s]+/?$') {
        throw 'network.json requires a wss:// origin in public_websocket_url.'
    }
    $env:OTHERGODS_PUBLIC_WEBSOCKET_URL = $publicWebSocketUrl.TrimEnd('/')
    $script:WebSocketPort = [int]$networkConfig.lobby_websocket_port
    $script:MatchPort = [int]$networkConfig.match_port
    if ($WebSocketPort -lt 1024 -or $WebSocketPort -gt 65535 -or $MatchPort -lt 1024 -or $MatchPort -gt 65472) {
        throw 'network.json contains an invalid backend port.'
    }
}

function Load-RecoveryEmailEnvironment {
    # Scheduled tasks may inherit an old environment from Task Scheduler.
    # Read current Machine values on each launch; no Windows reboot is needed.
    foreach ($name in @('OTHERGODS_GMAIL_ADDRESS', 'OTHERGODS_GMAIL_APP_PASSWORD', 'OTHERGODS_RESEND_API_KEY', 'OTHERGODS_RECOVERY_EMAIL_FROM')) {
        $value = [Environment]::GetEnvironmentVariable($name, 'Machine')
        if ($null -ne $value) {
            [Environment]::SetEnvironmentVariable($name, $value, 'Process')
        }
    }
}
$LifecycleMutexName = "Global\OtherGodsServerLifecycle"
$RetainedLogFilesPerPattern = 20

function Write-Log($m) {
    Add-Content -LiteralPath $Log -Value ("{0} {1}" -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $m)
}

function Get-ServerProcess {
    @(Get-Process -Name OtherGodsServer, OtherGodsServer_console, ClaudeOtherGodsServer, ClaudeOtherGodsServer_console -ErrorAction SilentlyContinue)
}

function Test-LobbyListener {
    $udpReady = @(Get-NetUDPEndpoint -LocalPort $LobbyPort -ErrorAction SilentlyContinue).Count -gt 0
    # The launcher always passes ws_port, even without a public URL or proxy.
    # Never accept an older UDP-only process as a healthy lobby.
    $webSocketReady = @(Get-NetTCPConnection -LocalPort $WebSocketPort -State Listen -ErrorAction SilentlyContinue |
        Where-Object { $_.LocalAddress -in @('127.0.0.1', '0.0.0.0') }).Count -gt 0
    return $udpReady -and $webSocketReady
}

function Write-ListenerStatus {
    $udpListeners = @(Get-NetUDPEndpoint -LocalPort $LobbyPort -ErrorAction SilentlyContinue)
    $webSocketListeners = @(Get-NetTCPConnection -LocalPort $WebSocketPort -State Listen -ErrorAction SilentlyContinue)
    $webSocketAddresses = ($webSocketListeners | ForEach-Object { $_.LocalAddress }) -join ', '
    Write-Log "Startup: listener status: UDP ${LobbyPort}=$($udpListeners.Count); WebSocket TCP ${WebSocketPort}=$($webSocketListeners.Count) addresses=[$webSocketAddresses] (requires IPv4 loopback access)."
    Write-Log "Startup: listener status: punch reflector UDP $PunchReflectorBasePort-$($PunchReflectorBasePort + $PunchReflectorPortAttempts - 1)=$(Get-PunchReflectorPort)"
}

## First UDP port in the reflector range the server has bound, or 0 when the
## reflector is not listening (old build or every fallback port was taken).
function Get-PunchReflectorPort {
    foreach ($port in ($PunchReflectorBasePort..($PunchReflectorBasePort + $PunchReflectorPortAttempts - 1))) {
        if (@(Get-NetUDPEndpoint -LocalPort $port -ErrorAction SilentlyContinue).Count -gt 0) {
            return $port
        }
    }
    return 0
}

## Log-only: a missing reflector never blocks the lobby, but without it
## client-hosted bot challenges stay "Not watchable" and spectators cannot
## connect. The Lightsail/Windows Firewall rules are external to this script.
function Write-PunchReflectorStatus {
    $reflectorPort = Get-PunchReflectorPort
    if ($reflectorPort -gt 0) {
        Write-Log "Startup: punch reflector listening on UDP $reflectorPort."
        return
    }
    Write-Log "Startup: WARNING: punch reflector is not listening on UDP $PunchReflectorBasePort-$($PunchReflectorBasePort + $PunchReflectorPortAttempts - 1); client-hosted bot challenges will show 'Not watchable'. Allow inbound UDP $PunchReflectorBasePort-$($PunchReflectorBasePort + $PunchReflectorPortAttempts - 1) in the Lightsail Networking tab and Windows Firewall, and confirm the deployed build includes the reflector."
}

## updater.log is append-only and shared by the startup, watchdog, and
## auto-update tasks, so nothing ever truncates it. Roll it to updater.log.1
## and updater.log.2 before it grows into a multi-megabyte file that is slow to
## read over RDP. Called while holding the lifecycle mutex, so the auto-update
## task cannot be mid-append during the move.
function Rotate-UpdaterLog {
    if (-not (Test-Path -LiteralPath $Log)) {
        return
    }
    try {
        if ((Get-Item -LiteralPath $Log).Length -lt $MaxUpdaterLogBytes) {
            return
        }
    } catch {
        return
    }
    for ($index = $RetainedUpdaterLogs - 1; $index -ge 1; $index--) {
        $from = "$Log.$index"
        $to = "$Log.$($index + 1)"
        if (Test-Path -LiteralPath $from) {
            Move-Item -LiteralPath $from -Destination $to -Force -ErrorAction SilentlyContinue
        }
    }
    Move-Item -LiteralPath $Log -Destination "$Log.1" -Force -ErrorAction SilentlyContinue
}

function Remove-OldLogs {
    param(
        [string]$Pattern
    )

    if (-not (Test-Path -LiteralPath $LogDir)) {
        return
    }

    Get-ChildItem -LiteralPath $LogDir -Filter $Pattern -File -ErrorAction SilentlyContinue |
        Sort-Object LastWriteTime -Descending |
        Select-Object -Skip $RetainedLogFilesPerPattern |
        Remove-Item -Force -ErrorAction SilentlyContinue
}

function Stop-StaleServerProcess {
    $serverProcesses = @(Get-ServerProcess)
    if ($serverProcesses.Count -eq 0) {
        return
    }
    foreach ($serverProcess in $serverProcesses) {
        try {
            Stop-Process -Id $serverProcess.Id -Force -ErrorAction Stop
            Write-Log "Startup: stopped stale process $($serverProcess.ProcessName) (PID $($serverProcess.Id))."
        } catch {
            Write-Log "Startup: failed to stop stale process $($serverProcess.ProcessName) (PID $($serverProcess.Id)): $($_.Exception.Message)"
        }
    }
    Start-Sleep -Seconds 2
}

function Resolve-LaunchPath {
    $preferredExistingExe = $ExeCandidates | Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
    if ($preferredExistingExe) {
        return $preferredExistingExe
    }
    return $PreferredExe
}

# The updater writes a shared maintenance file before it stops the lobby, and
# ends it after a clean restart. If the updater could not finish (crash, failed
# start, killed copy), that file would keep matches paused for its two-hour
# staleness bound, so end it here whenever the lobby is confirmed listening
# again. Nothing else ever sets this file.
function Complete-MaintenanceWindow {
    $maintenancePath = Join-Path $Root 'server_runtime\server_data\maintenance_state.json'
    if (-not (Test-Path -LiteralPath $maintenancePath)) {
        return
    }
    try {
        $state = Get-Content -LiteralPath $maintenancePath -Raw | ConvertFrom-Json
        if (-not $state.active) {
            return
        }
        $ended = [ordered]@{
            active     = $false
            ended_unix = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        }
        $json = $ended | ConvertTo-Json -Compress
        [System.IO.File]::WriteAllText($maintenancePath, $json, (New-Object System.Text.UTF8Encoding($false)))
        Write-Log "Startup: lobby is serving again; ended the stale maintenance window."
    } catch {
        Write-Log "Startup: could not clear $maintenancePath - $($_.Exception.Message)"
    }
}

$mutex = $null
$acquiredMutex = $false
if (-not $SkipMutex) {
    $mutex = New-Object System.Threading.Mutex($false, $LifecycleMutexName)
    try {
        $acquiredMutex = $mutex.WaitOne(0)
    } catch [System.Threading.AbandonedMutexException] {
        $acquiredMutex = $true
    }
    if (-not $acquiredMutex) {
        Write-Log "Startup: skipped because another lifecycle action is already running."
        return
    }
}

## The watchdog re-runs this script every minute, so the steady-state path has
## to be cheap. Initializing the WebSocket proxy spawns a full `caddy validate`
## (52 MB binary) and queries WMI plus firewall rules; doing that on every tick
## starves a small box and evicts the game server's pages. Only run the proxy
## bootstrap when the proxy is actually missing or stopped.
function Test-WebSocketProxyReady {
    if (-not (Test-Path -LiteralPath $ProxySetupScript)) {
        return $true
    }
    $proxyService = Get-Service -Name 'OtherGodsCaddy' -ErrorAction SilentlyContinue
    return ($null -ne $proxyService -and $proxyService.Status -eq 'Running')
}

try {
    Rotate-UpdaterLog
    Load-NetworkConfig
    # Load-NetworkConfig must run first: Test-LobbyListener checks the
    # network.json-derived WebSocket port. Both probes here are cheap socket and
    # service lookups, so a healthy server costs milliseconds, not a process spawn.
    if ((Test-LobbyListener) -and (Test-WebSocketProxyReady)) {
        Write-Log "Startup: lobby listeners already healthy on UDP $LobbyPort and WebSocket TCP $WebSocketPort."
        Write-PunchReflectorStatus
        Complete-MaintenanceWindow
        return
    }
    if (Test-Path -LiteralPath $ProxySetupScript) {
        try {
            & $ProxySetupScript -Root $Root
        } catch {
            # Keep the lobby available over UDP if Caddy is absent or cannot
            # start yet. The watchdog retries proxy setup on its next run.
            Write-Log "WebSocket proxy setup failed: $($_.Exception.Message)"
        }
    }
    Load-RecoveryEmailEnvironment
    $launchPath = Resolve-LaunchPath

    if (-not (Test-Path -LiteralPath $launchPath)) {
        Write-Log "Startup: executable missing at $launchPath"
        throw "Server executable not found at $launchPath"
    }

    if (Test-LobbyListener) {
        Write-Log "Startup: lobby listeners already healthy on UDP $LobbyPort and WebSocket TCP $WebSocketPort."
        Write-PunchReflectorStatus
        return
    }

    Write-ListenerStatus
    if (@(Get-ServerProcess).Count -gt 0) {
        Write-Log "Startup: process exists but required lobby listeners are missing; restarting with ws_port=$WebSocketPort."
        Stop-StaleServerProcess
    }

    New-Item -ItemType Directory -Force -Path $LogDir | Out-Null
    foreach ($pattern in @("server-*.stdout.log", "server-*.stderr.log", "server-*.godot.log", "server-*.trace.log")) {
        Remove-OldLogs -Pattern $pattern
    }

    $timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
    $godotLogPath = Join-Path $LogDir "server-$timestamp.godot.log"
    $tracePath = Join-Path $LogDir "server-$timestamp.trace.log"

    # Concurrent human-vs-human match cap. Six has been the operating value for
    # this box and has carried real tournaments without trouble; keep it pinned
    # here so a code-default change cannot quietly lower it. Server-bot
    # challenge matches run in the challenger's client, so this budget is
    # reserved for real human matches.
    $env:OTHERGODS_MAX_HUMAN_MATCHES = "6"

    $startArgs = @{
        FilePath = $launchPath
        ArgumentList = @(
            "--headless"
            "--log-file"
            $godotLogPath
            "--"
            "server_mode=lobby"
            # The lobby records the cutover once and reuses it on later starts.
            "ranked_season=2"
            "lobby_host=$LobbyHost"
            "lobby_port=$LobbyPort"
            "match_port=$MatchPort"
            "ws_port=$WebSocketPort"
            "trace_file=$tracePath"
        )
        WorkingDirectory = $Root
        WindowStyle = "Hidden"
        PassThru = $true
    }
    if ($launchPath.ToLowerInvariant().EndsWith("_console.exe")) {
        $stdoutPath = Join-Path $LogDir "server-$timestamp.stdout.log"
        $stderrPath = Join-Path $LogDir "server-$timestamp.stderr.log"
        $startArgs.RedirectStandardOutput = $stdoutPath
        $startArgs.RedirectStandardError = $stderrPath
        Write-Log "Startup: launching $launchPath with godot_log=$godotLogPath trace=$tracePath stdout=$stdoutPath stderr=$stderrPath"
    } else {
        Write-Log "Startup: launching $launchPath with godot_log=$godotLogPath trace=$tracePath"
    }

    $serverProcess = Start-Process @startArgs
    Write-Log "Startup: launched server process PID $($serverProcess.Id)."

    # Release the lifecycle mutex now that the process is launched. Holding it
    # during the listener-wait (up to 120s) blocks the updater and watchdog,
    # causing "skipped because another lifecycle action is already running"
    # and preventing updates from applying.
    if ($acquiredMutex -and $null -ne $mutex) {
        $mutex.ReleaseMutex() | Out-Null
        $acquiredMutex = $false
    }

    # Cold start loads stores, card catalog, and tournament state before binding
    # sockets, and Windows Defender may scan a newly-copied server binary.
    $startupTimeoutSeconds = 60
    $serverData = Join-Path $Root 'server_runtime\server_data'
    $hermesMigrationMarker = Join-Path $serverData '.hermes_psychopompos_v1\complete'
    if ((Test-Path -LiteralPath $serverData -PathType Container) -and -not (Test-Path -LiteralPath $hermesMigrationMarker)) {
        # The first updated lobby scans archived results before opening listeners.
        $startupTimeoutSeconds = 120
    }
    $listenerReady = $false
    foreach ($attempt in 1..$startupTimeoutSeconds) {
        Start-Sleep -Seconds 1
        if (Test-LobbyListener) {
            $listenerReady = $true
            break
        }
        if ($serverProcess.HasExited) {
            Write-Log "Startup: server process exited during startup with code $($serverProcess.ExitCode)."
            break
        }
    }

    if ($listenerReady) {
        Write-Log "Startup: lobby listeners recovered on UDP $LobbyPort and WebSocket TCP $WebSocketPort."
        Write-PunchReflectorStatus
        Complete-MaintenanceWindow
        return
    }

    Write-ListenerStatus
    $startupFailure = "Startup: required lobby listeners on UDP $LobbyPort and WebSocket TCP $WebSocketPort did not become ready within ${startupTimeoutSeconds}s. Check $godotLogPath and $tracePath."
    Write-Log $startupFailure
    throw $startupFailure
} finally {
    if ($acquiredMutex -and $null -ne $mutex) {
        $mutex.ReleaseMutex() | Out-Null
    }
    if ($null -ne $mutex) {
        $mutex.Dispose()
    }
}
