param(
    [switch]$Tournament,
    [switch]$TournamentMultiRound
)

if ($TournamentMultiRound) {
    $Tournament = $true
}

$tmp = $PSScriptRoot
. (Join-Path $tmp 'GodotPortableEnv.ps1')
$project = Get-GodotProjectRoot
$godot = Resolve-GodotExecutable
$tmp = Join-Path $project 'scripts\tmp'
$null = Set-GodotPortableEnvironment -ProjectRoot $project
$roomFile = Join-Path $tmp 'smoke_room_code.txt'
$hostResult = Join-Path $tmp 'smoke_host_result.txt'
$clientResult = Join-Path $tmp 'smoke_client_result.txt'
$lobbyPidFile = Join-Path $tmp 'smoke_lobby_pid.txt'
$lobbyReadyFile = Join-Path $tmp 'smoke_lobby_ready.txt'
$matchFile = Join-Path $tmp 'smoke_match_id.txt'
$tournamentFile = Join-Path $tmp 'smoke_tournament_id.txt'
$hostLog = Join-Path $tmp 'smoke_host.log'
$clientLog = Join-Path $tmp 'smoke_client.log'
$hostTrace = Join-Path $tmp 'smoke_host.trace.log'
$clientTrace = Join-Path $tmp 'smoke_client.trace.log'
$lobbyServerTrace = Join-Path $tmp 'smoke_lobby_server.trace.log'
$lobbyServerLog = Join-Path $tmp 'smoke_lobby_server.log'
$lobbyPort = 22445
$matchPort = 12445
$smokeTimeout = if ($TournamentMultiRound) { 420 } elseif ($Tournament) { 240 } else { 180 }
$harnessTimeoutSeconds = if ($TournamentMultiRound) { 900 } elseif ($Tournament) { 420 } else { 300 }
$verificationFailures = @()

function Get-SmokeStatus {
    param(
        [string]$Path
    )

    if (-not (Test-Path $Path)) {
        return ''
    }

    return (Get-Content $Path -Raw).Trim()
}

function Get-ServerDataPaths {
    $projectName = 'OtherGods'
    $projectConfig = Join-Path $project 'project.godot'
    if (Test-Path $projectConfig) {
        $configText = Get-Content $projectConfig -Raw
        if ($configText -match '(?m)^config/name\s*=\s*"([^"]+)"') {
            $projectName = $Matches[1]
        }
    }
    $userData = Join-Path $env:APPDATA "Godot\app_userdata\$projectName"
    return @{
        UserData = $userData
        ServerData = (Join-Path $userData 'server_data')
        DedicatedMatches = (Join-Path $userData 'dedicated_matches')
    }
}

function Test-TournamentLaunchConfig {
    param(
        [string]$Path,
        [string]$ExpectedTournamentId
    )

    if (-not (Test-Path $Path)) {
        return 'launch config file missing'
    }

    try {
        $config = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    } catch {
        return "launch config parse failed: $($_.Exception.Message)"
    }

    if ([string]$config.tournament_id -ne $ExpectedTournamentId) {
        return "launch config tournament_id=$($config.tournament_id)"
    }
    if ([string]$config.tournament_match_key -notmatch '^r1m[1-9][0-9]*$') {
        return "launch config tournament_match_key=$($config.tournament_match_key)"
    }
    if ([string]$config.tournament_round_label -ne 'Round 1') {
        return "launch config tournament_round_label=$($config.tournament_round_label)"
    }
    if ($config.is_ranked -ne $true) {
        return "launch config is_ranked=$($config.is_ranked)"
    }
    if ([string]$config.server_mode -ne 'dedicated_headless') {
        return "launch config server_mode=$($config.server_mode)"
    }
    if (-not [string]::IsNullOrWhiteSpace([string]$config.host_session_id)) {
        return 'launch config unexpectedly used a player host'
    }

    $identities = @()
    if ($null -ne $config.player_identity_by_session) {
        $identities = @($config.player_identity_by_session.PSObject.Properties | ForEach-Object { $_.Value })
    }
    $botSeats = @($identities | Where-Object { $_.is_bot -eq $true })
    if ($botSeats.Count -lt 1) {
        return 'launch config has no server bot seat'
    }

    return ''
}

function Find-TournamentResultFile {
    param(
        [string]$ResultsDir,
        [string]$MatchId
    )

    if ([string]::IsNullOrWhiteSpace($MatchId) -or -not (Test-Path $ResultsDir)) {
        return ''
    }

    foreach ($candidate in Get-ChildItem -LiteralPath $ResultsDir -Filter '*.json' -File) {
        $text = Get-Content -LiteralPath $candidate.FullName -Raw
        if ($text -match '"match_id"\s*:\s*"([^"]+)"' -and $Matches[1] -eq $MatchId) {
            return $candidate.FullName
        }
    }
    return ''
}

function Test-TournamentResultFile {
    param(
        [string]$Path,
        [string]$ExpectedTournamentId,
        [string]$ExpectedMatchId,
        [string]$ExpectedMatchKey = 'r1m1',
        [bool]$ExpectBotSelfPlay = $false,
        [string]$ExpectedServerMode = 'dedicated_headless'
    )

    if ([string]::IsNullOrWhiteSpace($Path)) {
        return 'authoritative result file missing'
    }

    try {
        $result = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json
    } catch {
        return "authoritative result parse failed: $($_.Exception.Message)"
    }

    if ([string]$result.match_id -ne $ExpectedMatchId) {
        return "authoritative result match_id=$($result.match_id)"
    }
    if ([string]$result.tournament_id -ne $ExpectedTournamentId) {
        return "authoritative result tournament_id=$($result.tournament_id)"
    }
    if ([string]$result.tournament_match_key -ne $ExpectedMatchKey) {
        return "authoritative result tournament_match_key=$($result.tournament_match_key)"
    }
    # Rated tournament games advance the human ladder unless both seats are
    # bots, where only the bot ladder moves.
    $expectedAdvancesRank = -not $ExpectBotSelfPlay
    if ($result.advances_rank -ne $expectedAdvancesRank) {
        return "authoritative result advances_rank=$($result.advances_rank) expected=$expectedAdvancesRank"
    }
    if ([string]$result.server_mode -ne $ExpectedServerMode) {
        return "authoritative result server_mode=$($result.server_mode) expected=$ExpectedServerMode"
    }
    if ($result.has_bot -ne $true) {
        return "authoritative result has_bot=$($result.has_bot)"
    }
    if ($result.is_bot_self_play -ne $ExpectBotSelfPlay) {
        return "authoritative result is_bot_self_play=$($result.is_bot_self_play)"
    }
    if ($null -eq $result.series) {
        return 'authoritative result has no series snapshot'
    }

    return ''
}

foreach ($path in @($roomFile, $hostResult, $clientResult, $lobbyPidFile, $lobbyReadyFile, $matchFile, $tournamentFile, $hostLog, $clientLog, $hostTrace, $clientTrace, $lobbyServerTrace, $lobbyServerLog)) {
    if (Test-Path $path) {
        Remove-Item -LiteralPath $path -Force
    }
}

$smokeUsername = "TourneyAdmin$(Get-Random -Minimum 1000 -Maximum 9999)"
if ($Tournament) {
    # The spawned lobby inherits this variable and promotes the generated
    # smoke account to tournament admin for this run only.
    $env:OTHERGODS_ADMIN_USERNAMES = $smokeUsername
} else {
    Remove-Item Env:OTHERGODS_ADMIN_USERNAMES -ErrorAction SilentlyContinue
}

if ($Tournament) {
    $hostArgs = @(
        '--audio-driver', 'Dummy',
        '--path', $project,
        '--log-file', $hostLog,
        '--',
        'smoke_role=tournament_admin',
        'smoke_ip=127.0.0.1',
        'smoke_name=TourneyAdmin',
        ('smoke_username=' + $smokeUsername),
        ('smoke_lobby_port=' + $lobbyPort),
        ('smoke_match_port=' + $matchPort),
        ('smoke_room_file=' + $roomFile),
        ('smoke_result_file=' + $hostResult),
        ('smoke_trace_file=' + $hostTrace),
        ('smoke_lobby_server_trace_file=' + $lobbyServerTrace),
        ('smoke_lobby_server_log_file=' + $lobbyServerLog),
        ('smoke_lobby_pid_file=' + $lobbyPidFile),
        ('smoke_lobby_ready_file=' + $lobbyReadyFile),
        ('smoke_match_file=' + $matchFile),
        ('smoke_tournament_file=' + $tournamentFile),
        ('smoke_timeout=' + $smokeTimeout)
    )
    if ($TournamentMultiRound) {
        $hostArgs += 'smoke_tournament_multi_round=1'
    }
} else {
    $hostArgs = @(
        '--audio-driver', 'Dummy',
        '--path', $project,
        '--log-file', $hostLog,
        '--',
        'smoke_role=host',
        'smoke_ip=127.0.0.1',
        'smoke_name=SmokeHost',
        ('smoke_lobby_port=' + $lobbyPort),
        ('smoke_match_port=' + $matchPort),
        ('smoke_room_file=' + $roomFile),
        ('smoke_result_file=' + $hostResult),
        ('smoke_trace_file=' + $hostTrace),
        ('smoke_lobby_server_trace_file=' + $lobbyServerTrace),
        ('smoke_lobby_server_log_file=' + $lobbyServerLog),
        ('smoke_lobby_pid_file=' + $lobbyPidFile),
        ('smoke_lobby_ready_file=' + $lobbyReadyFile),
        ('smoke_timeout=' + $smokeTimeout)
    )
}

if ($Tournament) {
    $clientArgs = @()
} else {
    $clientArgs = @(
        '--audio-driver', 'Dummy',
        '--path', $project,
        '--log-file', $clientLog,
        '--',
        'smoke_role=client',
        'smoke_ip=127.0.0.1',
        'smoke_name=SmokeClient',
        ('smoke_lobby_port=' + $lobbyPort),
        ('smoke_match_port=' + $matchPort),
        ('smoke_room_file=' + $roomFile),
        ('smoke_result_file=' + $clientResult),
        ('smoke_trace_file=' + $clientTrace),
        ('smoke_timeout=' + $smokeTimeout)
    )
}

$hostProc = Start-Process -FilePath $godot -ArgumentList $hostArgs -PassThru
Start-Sleep -Milliseconds 1000
$clientProc = $null
if (-not $Tournament) {
    $clientProc = Start-Process -FilePath $godot -ArgumentList $clientArgs -PassThru
}

$paths = Get-ServerDataPaths
$launchConfigStatus = if ($Tournament) { 'pending' } else { 'skipped' }
$resultFileStatus = if ($Tournament) { 'pending' } else { 'skipped' }
$deadline = (Get-Date).AddSeconds($harnessTimeoutSeconds)
while ((Get-Date) -lt $deadline) {
    $hostStatus = Get-SmokeStatus -Path $hostResult
    $clientStatus = Get-SmokeStatus -Path $clientResult
    $hostDone = $hostStatus -match '^(PASS|FAIL):'
    $clientDone = $clientStatus -match '^(PASS|FAIL):'
    if ($Tournament -and $hostDone) {
        break
    }
    if (-not $Tournament -and $hostDone -and $clientDone) {
        break
    }
    if ($Tournament -and $launchConfigStatus -eq 'pending') {
        $matchId = Get-SmokeStatus -Path $matchFile
        $tournamentId = Get-SmokeStatus -Path $tournamentFile
        if (-not [string]::IsNullOrWhiteSpace($matchId) -and -not [string]::IsNullOrWhiteSpace($tournamentId)) {
            $launchPath = Join-Path $paths.DedicatedMatches "$matchId.json"
            $launchError = Test-TournamentLaunchConfig -Path $launchPath -ExpectedTournamentId $tournamentId
            if ([string]::IsNullOrWhiteSpace($launchError)) {
                $launchConfigStatus = 'PASS'
            } elseif (Test-Path $launchPath) {
                # The supervisor removes the launch config when the match ends,
                # so only a parse/field mismatch is a definitive failure here.
                $launchConfigStatus = "FAIL:$launchError"
                $verificationFailures += "launch config: $launchError"
            }
        }
    }
    Start-Sleep -Milliseconds $(if ($Tournament) { 150 } else { 500 })
}

$finalHostStatus = Get-SmokeStatus -Path $hostResult
$finalClientStatus = Get-SmokeStatus -Path $clientResult

foreach ($proc in @($hostProc, $clientProc)) {
    if ($null -ne $proc) {
        try {
            if (-not $proc.HasExited) {
                Stop-Process -Id $proc.Id -Force
            }
        } catch {
        }
    }
}

if (Test-Path $lobbyPidFile) {
    try {
        $lobbyPid = [int]((Get-Content $lobbyPidFile -Raw).Trim())
        if ($lobbyPid -gt 0) {
            Stop-Process -Id $lobbyPid -Force -ErrorAction SilentlyContinue
        }
    } catch {
    }
}

$tournamentId = Get-SmokeStatus -Path $tournamentFile
$matchId = Get-SmokeStatus -Path $matchFile
if ($Tournament) {
    $resultsDir = Join-Path $paths.ServerData 'match_history_results'
    $tournamentPath = ''
    $tournamentData = $null
    if (-not [string]::IsNullOrWhiteSpace($tournamentId)) {
        $tournamentPath = Join-Path $paths.ServerData "tournaments\$tournamentId.json"
        if (Test-Path $tournamentPath) {
            try {
                $tournamentData = Get-Content -LiteralPath $tournamentPath -Raw | ConvertFrom-Json
            } catch {
            }
        }
    }

    if ($TournamentMultiRound) {
        $hostFlow = Get-SmokeStatus -Path $hostTrace
        if ($hostFlow -notmatch '(?ms)^tournament_flow:volunteer_result [^\r\n]+ success=true\r?\n.*?^tournament_flow:request_bot_work\r?$') {
            $verificationFailures += 'volunteer did not request more tournament work after submitting a result'
        }
        $cancelled = [regex]::Match($hostFlow, '(?m)^tournament_flow:volunteer_cancelled key=(?<key>\S+) job=(?<job>\S+)\r?$')
        $assignments = [regex]::Matches($hostFlow, '(?m)^tournament_flow:volunteer_assigned key=(?<key>\S+) job=(?<job>\S+)\r?$')
        $reassigned = @($assignments | Where-Object {
            ($_.Index -gt $cancelled.Index) -and
            ($_.Groups['key'].Value -eq $cancelled.Groups['key'].Value) -and
            ($_.Groups['job'].Value -ne $cancelled.Groups['job'].Value)
        })
        if (-not $cancelled.Success -or $reassigned.Count -eq 0) {
            $verificationFailures += 'cancelled tournament pairing was not reassigned under a fresh volunteer job'
        }
        if ($hostFlow -notmatch '(?m)^tournament_flow:volunteer_survived_navigation\r?$') {
            $verificationFailures += 'volunteer hosting did not survive page navigation'
        }
        if ($hostFlow -notmatch '(?m)^tournament_flow:volunteer_spectator_received_live_state\r?$') {
            $verificationFailures += 'spectator did not receive live volunteer match state'
        }
        if ($null -eq $tournamentData) {
            $resultFileStatus = 'FAIL:tournament state file missing'
            $verificationFailures += 'tournament state file missing'
        } else {
            $doneMatches = @($tournamentData.matches | Where-Object {
                [string]$_.state -eq 'done' -and -not [string]::IsNullOrWhiteSpace([string]$_.server_match_id)
            })
            if ($doneMatches.Count -lt 3) {
                $resultFileStatus = "FAIL:expected 3 completed bracket matches, found $($doneMatches.Count)"
                $verificationFailures += "expected 3 completed bracket matches, found $($doneMatches.Count)"
            }
            $verifiedMatches = 0
            $humanMatches = 0
            $botMatches = 0
            foreach ($bracketMatch in $doneMatches) {
                $aMatches = @($tournamentData.entrants | Where-Object {
                    [string]$_.entrant_id -eq [string]$bracketMatch.a_entrant_id
                })
                $bMatches = @($tournamentData.entrants | Where-Object {
                    [string]$_.entrant_id -eq [string]$bracketMatch.b_entrant_id
                })
                $aKind = if ($aMatches.Count -gt 0) { [string]$aMatches[0].kind } else { '' }
                $bKind = if ($bMatches.Count -gt 0) { [string]$bMatches[0].kind } else { '' }
                $expectSelfPlay = ($aKind -eq 'bot' -and $bKind -eq 'bot')
                # Human-vs-bot bracket matches stay on supervised dedicated
                # authority; bot-vs-bot matches may be hosted by the volunteer
                # client worker while the lobby still writes the result.
                $expectedServerMode = if ($expectSelfPlay) { 'local_bot_host' } else { 'dedicated_headless' }
                $matchResultPath = Find-TournamentResultFile -ResultsDir $resultsDir -MatchId ([string]$bracketMatch.server_match_id)
                $matchError = Test-TournamentResultFile -Path $matchResultPath `
                    -ExpectedTournamentId $tournamentId `
                    -ExpectedMatchId ([string]$bracketMatch.server_match_id) `
                    -ExpectedMatchKey ([string]$bracketMatch.key) `
                    -ExpectBotSelfPlay $expectSelfPlay `
                    -ExpectedServerMode $expectedServerMode
                if (-not [string]::IsNullOrWhiteSpace($matchError)) {
                    $verificationFailures += "authoritative result for $($bracketMatch.key): $matchError"
                    continue
                }
                $verifiedMatches++
                if ($expectSelfPlay) {
                    $botMatches++
                } else {
                    try {
                        $matchResult = Get-Content -LiteralPath $matchResultPath -Raw | ConvertFrom-Json
                        $humanSeats = @($matchResult.players | Where-Object { [string]$_.username -eq $smokeUsername })
                        if ($humanSeats.Count -lt 1) {
                            $verificationFailures += "authoritative result for $($bracketMatch.key) had no smoke human seat"
                        } else {
                            $humanMatches++
                        }
                    } catch {
                        $verificationFailures += "authoritative result for $($bracketMatch.key) could not be read"
                    }
                }
            }
            $finalMatches = @($doneMatches | Where-Object { [string]$_.key -eq 'r2m1' })
            if ($finalMatches.Count -ne 1) {
                $verificationFailures += 'final bracket match r2m1 was not completed'
            } elseif ([string]$finalMatches[0].winner_entrant_id -ne [string]$tournamentData.champion_entrant_id) {
                $verificationFailures += 'bracket champion does not match final winner'
            }
            if ($verifiedMatches -lt 3 -or $humanMatches -lt 1 -or $botMatches -lt 1) {
                $verificationFailures += "bracket supervision proof incomplete: verified=$verifiedMatches human=$humanMatches bot_self_play=$botMatches"
            }
            if ($verificationFailures.Count -eq 0) {
                $resultFileStatus = 'PASS'
            } else {
                $resultFileStatus = 'FAIL:bracket result verification failed'
            }
        }
    } else {
        $resultPath = Find-TournamentResultFile -ResultsDir $resultsDir -MatchId $matchId
        $resultError = Test-TournamentResultFile -Path $resultPath -ExpectedTournamentId $tournamentId -ExpectedMatchId $matchId
        if ([string]::IsNullOrWhiteSpace($resultError)) {
            $resultFileStatus = 'PASS'
        } else {
            $resultFileStatus = "FAIL:$resultError"
            $verificationFailures += "authoritative result: $resultError"
        }
    }
    if ($launchConfigStatus -eq 'pending') {
        if ($resultFileStatus -eq 'PASS') {
            # The supervisor deletes the live config on close. A result file
            # stamped with dedicated_headless + a bot seat proves the same
            # supervised authority even when the poll missed the live file.
            $launchConfigStatus = 'PASS:verified_by_result_file'
        } else {
            $launchConfigStatus = 'FAIL:launch config was not observed while the match was live'
            $verificationFailures += 'launch config was not observed while the match was live'
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($tournamentPath) -and (Test-Path $tournamentPath)) {
        Remove-Item -LiteralPath $tournamentPath -Force -ErrorAction SilentlyContinue
    }
}

Write-Output 'HOST_RESULT:'
if ($finalHostStatus) {
    Write-Output $finalHostStatus
} else {
    Write-Output 'MISSING'
}

Write-Output 'CLIENT_RESULT:'
if ($finalClientStatus) {
    Write-Output $finalClientStatus
} else {
    Write-Output 'MISSING'
}

Write-Output 'TOURNAMENT_LAUNCH_CONFIG:'
Write-Output $launchConfigStatus

Write-Output 'TOURNAMENT_RESULT_FILE:'
Write-Output $resultFileStatus

Write-Output 'ROOM_CODE:'
if (Test-Path $roomFile) {
    Get-Content $roomFile
} else {
    Write-Output 'MISSING'
}

Write-Output 'HOST_LOG:'
if (Test-Path $hostLog) {
    Get-Content $hostLog
} else {
    Write-Output 'MISSING'
}

Write-Output 'CLIENT_LOG:'
if (Test-Path $clientLog) {
    Get-Content $clientLog
} else {
    Write-Output 'MISSING'
}

Write-Output 'HOST_TRACE:'
if (Test-Path $hostTrace) {
    Get-Content $hostTrace
} else {
    Write-Output 'MISSING'
}

Write-Output 'CLIENT_TRACE:'
if (Test-Path $clientTrace) {
    Get-Content $clientTrace
} else {
    Write-Output 'MISSING'
}

Write-Output 'LOBBY_SERVER_TRACE:'
if (Test-Path $lobbyServerTrace) {
    Get-Content $lobbyServerTrace
} else {
    Write-Output 'MISSING'
}

Write-Output 'LOBBY_SERVER_LOG:'
if (Test-Path $lobbyServerLog) {
    Get-Content $lobbyServerLog
} else {
    Write-Output 'MISSING'
}

$failed = $finalHostStatus -match '^FAIL:' -or [string]::IsNullOrWhiteSpace($finalHostStatus)
if ($Tournament) {
    $failed = $failed -or $verificationFailures.Count -gt 0
} elseif ($finalClientStatus -match '^FAIL:' -or [string]::IsNullOrWhiteSpace($finalClientStatus)) {
    $failed = $true
}
if ($failed) {
    exit 1
}
exit 0
