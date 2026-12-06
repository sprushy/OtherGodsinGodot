# Admin-Run Tournament Plan

## Goal

Let an admin (an account listed in `OTHERGODS_ADMIN_USERNAMES`, already surfaced as
`is_admin` on the lobby session) create, seed, run, and score a tournament from
the lobby, with every match running through the existing authoritative match
pipeline and every result coming from a match server instead of a client.

Bots can be entrants. A bot is a server-owned seat with a server-chosen deck,
driven by the same `PracticeFuzzPlayerBot` brain the ladder bots use, so a
tournament can run with any mix of humans and bots: human vs human, human vs
bot, or bot vs bot.

Non-goals for the first version:

- no prize/economy payouts
- no Swiss or double elimination (single elimination only)
- no custom bot brains or per-entrant difficulty settings
- no automated scheduling across days

## What Already Exists And Should Be Reused

| Need | Existing mechanism |
| --- | --- |
| Admin identity | `LobbyServer._is_admin_username` / `_is_admin_account`, `OTHERGODS_ADMIN_USERNAMES`, `is_admin` on the session |
| Admin capability flags to the client | `_complete_login_for_peer` sends `can_see_players_online`, `can_host_top_50_bot_matches`, `can_view_quarantined_bots`; `LobbyClient` stores them |
| Admin tool UI | Bot-league section in `scripts/Other/MainMenu.gd` (`_build_bot_league_section`), gated buttons that call `LobbyClient.request_*` |
| Request dispatch + validation | `LobbyServer._handle_request` and `LobbyProtocol.validate_request` |
| Room model | `LobbyRoom` (2 members, ready + valid deck, `best_of` 1 or 3) |
| Match launch | `LobbyServer._assign_match` -> `MatchSupervisor.create_match` (dedicated subprocess, capacity gate, reconnect, spectators) |
| Best-of-3 series | `MatchSession.configure_series_format`, `series_wins_by_session`, reinforcement phase between games |
| Deck resolution + validation | `LobbyServer._submit_deck_for_session` -> `DeckStore.get_deck` + `DeckValidator` |
| Match end hook | `MatchSupervisor.close_match` -> `match_closed` -> `LobbyServer._on_match_closed` |
| Result records | `MatchHistoryStore.record_completed_match` writes one JSON per dedicated match in `server_data/match_history_results` |
| Persistence | `JsonStore` + `ServerPaths.get_server_data_file_path` |
| Spectating | `_observe_room_for_session`, watchable room entries |
| Capacity limits | `MatchSupervisor.get_human_match_capacity_blocker`, `OTHERGODS_MAX_HUMAN_MATCHES` (6 on the production box) |
| Bot seats | `_create_server_bot_session`, `_apply_server_bot_deck`, `_build_fresh_bot_deck_submission`, `_remove_server_bot_session` |
| Bot brain in a supervised match | `HeadlessMatchServer._attach_server_bots_for_match` attaches `ServerBotGameInput` + `PracticeFuzzPlayerBot` to every bot seat, in any match (not only self-play) |
| Bot-vs-bot supervised launch | `room.is_bot_self_play = true` + `_assign_match` (see `_launch_bot_self_play`) |

## Shape

```
MainMenu (player panel)  ──┐
MainMenu (admin panel)   ──┼── LobbyClient ── LobbyServer ── TournamentRunner
                           │                      │                 │
                           │                      ├── LobbyRoom(s) ──┴── MatchSupervisor
                           │                      │                        │
                           │                      └── MatchHistoryStore     └── HeadlessMatchServer (authoritative)
                           └── MATCH_ASSIGNED ── MatchClient (normal match flow)
```

A tournament is a bracket object on the lobby. Each pairing becomes a normal
`LobbyRoom` with two members (human and/or bot), two server-side deck
submissions, and both ready flags set. Everything after that (assignment,
reconnect, spectating, series, result writing) is the existing path.

## Tournament Model

`scripts/server/Tournament.gd` (`class_name Tournament`, `RefCounted`):

```
id: String                     # "tour_XXXXXXXX"
name: String
organizer_account_id: String
status: String                 # draft | registration | seeded | live | finished | cancelled
format: String                 # "single_elim"
size: int                      # 4, 8, 16, 32, or 64
best_of: int                   # 1 or 3
deck_policy: String            # "locked" | "per_round"
auto_advance: bool             # open next round when the current one completes
max_concurrent_matches: int    # assignment queue width
registration_closes_unix: int
round_deadline_seconds: int
round: int                     # 0 before start, 1..N
entrants: Array[Dictionary]
matches: Array[Dictionary]     # keyed by round + slot
admin_log: Array[Dictionary]   # every admin mutation, for disputes
```

Entrant:

```
entrant_id: String             # "account:<account_id>" or "bot:<lobby_session_id>"
kind: String                   # "human" | "bot"
account_id: String             # humans
lobby_session_id: String       # resolved at pairing time (humans) or created for bots
username, player_name, seed
status: registered | checked_in | eliminated | disqualified | winner
deck: {deck_name, deck_id, cards, reinforcements, special_setup, deck_hash}
bot: {god_name, list_id, bot_name, deck_source}   # bots only
```

Match:

```
key: "r2m1"                    # stable bracket key
round: int
slot: int
a_entrant_id, b_entrant_id     # "" means a bye
winner_entrant_id: String
state: pending | waiting_for_players | room_open | assigned | live | done | void
lobby_room_id, server_match_id
score: {a: int, b: int}
deadline_unix: int
last_assignment_error: String
```

Persistence: `server_data/tournaments/<id>.json` via `JsonStore.save_json` on
every transition. Small files, no database. `TournamentStore` wraps
load/save/list/delete and keeps an in-memory cache.

## Protocol Additions (`scripts/network/LobbyProtocol.gd`)

Client -> server:

| Message | Payload | Gate |
| --- | --- | --- |
| `list_tournaments` | `{}` | signed in |
| `request_tournament` | `{tournament_id}` | signed in |
| `register_tournament` | `{tournament_id, deck_id}` (locked) or `{}` (per-round) | signed in, account |
| `unregister_tournament` | `{tournament_id}` | signed in |
| `admin_create_tournament` | `{name, size, best_of, deck_policy, auto_advance, max_concurrent_matches}` | admin |
| `admin_update_tournament` | `{tournament_id, name?, size?, registration_closes_unix?, round_deadline_seconds?, max_concurrent_matches?}` | admin |
| `admin_set_tournament_status` | `{tournament_id, action: "open_registration"\|"close_registration"\|"seed"\|"start"\|"pause"\|"resume"\|"cancel", seed_mode?, seeds?, require_current_roster?}` | admin |
| `admin_add_tournament_bot` | `{tournament_id, count, god_name?, list_id?, bot_name_prefix?}` | admin |
| `admin_remove_tournament_entrant` | `{tournament_id, entrant_id}` | admin |
| `admin_advance_tournament_round` | `{tournament_id}` | admin |
| `admin_report_tournament_result` | `{tournament_id, match_key, winner_entrant_id}` | admin |
| `admin_disqualify_entrant` | `{tournament_id, entrant_id, reason}` | admin |

Server -> client:

| Message | Payload |
| --- | --- |
| `tournament_list` | `{tournaments: [{id, name, status, size, best_of, round, entrant_count, human_count, bot_count, registration_closes_unix, your_status}]}` |
| `tournament_snapshot` | full public bracket + entrants + your registration/match state |
| `tournament_result` | `{success, message, tournament_id}` for register/unregister/admin actions |

Notes:

- Keep `validate_request` cases small: `tournament_id` must be a non-empty
  string <= 64 chars, `size` in `[4, 8, 16, 32, 64]`, `best_of` in `[1, 3]`,
  `deck_policy` in `["locked", "per_round"]`, bot `count` in `[1, size]`.
- Add `can_run_tournaments` to the login/reconnect capability payloads (same
  place as `can_view_quarantined_bots`) so the client can show the admin panel.
  Do not rely on the client to enforce anything.
- Tournament match metadata rides on the existing `MATCH_ASSIGNED` payload
  (`MatchSession.to_match_info`) as `tournament_id`, `tournament_match_key`,
  `tournament_round_label`; no new match-handoff message is needed.

## Server Components

New:

- `scripts/server/Tournament.gd` - data + bracket helpers (seed order, byes,
  winner propagation, snapshot builder).
- `scripts/server/TournamentStore.gd` - JSON persistence and listing.
- `scripts/server/TournamentRunner.gd` - round engine and assignment queue.
  Holds a `lobby` reference and is ticked from `LobbyServer._process`. Kept out
  of `LobbyServer.gd` (already ~260 KB) but calls its existing helpers
  (`_create_room_for_session`, `_leave_room_for_session`, `_assign_match`,
  `_send_to_session`, `_is_admin_account`, `_resolve_account_deck_submission`,
  `_create_server_bot_session`, `_apply_server_bot_deck`).

Edits to existing files:

1. `scripts/server/LobbyRoom.gd`
   - add `tournament_id: String` and `tournament_match_key: String`
   - include them in `to_snapshot` / `to_room_list_entry` (display name for
     spectators, and so `_on_match_closed` can identify the bracket match)
2. `scripts/server/LobbyServer.gd`
   - construct the runner in `_ready` / `start_server`, tick it in `_process`
   - add request cases in `_handle_request`
   - `_assign_match`: when `room.tournament_id` is non-empty, skip the
     `_is_server_bot_challenge_room` -> `_assign_local_bot_match` branch (that
     path is client-authoritative). Human-vs-bot rooms go to
     `match_supervisor.create_match`; bot-vs-bot rooms
     (`room.is_bot_self_play = true`) queue local bot work for a volunteer
     client worker and let the lobby record the reported result.
   - `_on_match_closed`: handle tournament rooms *before* the
     `_room_has_server_bot` short-circuit, hand off to
     `tournament_runner.on_match_closed(room, final_status)`, and close the room
     instead of `reset_after_match()`
   - `_expire_stale_seeks` and `_prune_excess_open_seeks_for_session`: skip
     tournament rooms (their own deadlines apply)
   - `_is_available_server_bot_seek`: return `false` for rooms with a
     `tournament_id` so the public cannot be matched into a bracket pairing
   - `_join_room_for_session`: reject joins to a room with a `tournament_id`
     ("This room is reserved for a tournament match."); allow
     `_observe_room_for_session` so spectating still works
   - `_should_try_player_host`: return `false` when `room.tournament_id` is set
     (player-hosted authority is client-side and must not decide a bracket)
   - `_build_room_list`: keep tournament rooms visible and watchable, tag them
     with `tournament_name` and the bracket match key
   - `_submit_deck_for_session`: extract
     `_resolve_account_deck_submission(account_id, deck_id) -> Dictionary`
     (deck lookup + validation result) so registration and per-round
     submissions reuse exactly the same rules
   - expose `can_run_tournaments` in the login/reconnect capability payload
3. `scripts/server/MatchSession.gd`
   - add `tournament_id`, `tournament_match_key`, `tournament_round_label`
   - copy them in `to_match_info`, `to_launch_config`, `from_launch_config`,
     `from_match_info`
4. `scripts/server/MatchSupervisor.gd`
   - `create_match(..., tournament_context: Dictionary = {})` stores the context
     on the session before launching (launch config carries it)
5. `scripts/server/HeadlessMatchServer.gd`
   - `_record_match_result`: tournament sessions are rated, so a finished
     tournament game writes a normal result file. `advances_rank` is true for
     human-involving pairings and bot-vs-bot pairings both move the bot ladder.
6. `scripts/server/MatchHistoryStore.gd`
   - add a public `get_match_entry(match_id)` that ensures the store and the
     dedicated result files are loaded, then returns the entry. The tournament
     runner uses it to read the winning seat.

## Bot Entrants

Bots are first-class entrants, not a separate mode.

### Creating a bot entrant

`admin_add_tournament_bot` runs only while `status` is `draft`,
`registration`, or `seeded`:

1. `_create_server_bot_session()` -> lobby session with `is_bot = true`,
   `bot_type = SERVER_BOT_TYPE_FUZZ`, `connected = true`, no peer.
2. Pick a deck: `_build_fresh_bot_deck_submission(extra_reserved, best_of,
   god_name)` (optionally a specific `list_id` from `_bot_pool(best_of)` via
   `_validate_server_bot_deck`). Pass cumulative reserved gods so a batch of
   bots does not all draw the same god.
3. Store the deck on the entrant exactly like a human deck submission
   (`deck_hash` included) and record `entrant_id = "bot:<session_id>"`.
4. Set the display name from the deck/bot name; `_apply_server_bot_deck` will
   also stamp `player_name`/`username` when the pairing room is built.

"Fill bracket with bots" is a convenience action: add bots until the entrant
count reaches the next power of two, or until `size`.

### How bot pairings are played

| Pairing | Room setup | Match path |
| --- | --- | --- |
| human vs human | normal room | `create_match`, dedicated/in-process |
| human vs bot | normal room, one bot member, `is_bot_self_play = false` | `create_match`, **dedicated** (`require_dedicated` is true when any seat is a bot) |
| bot vs bot | `room.is_bot_self_play = true` | volunteer client bot worker assigned through `BOT_WORK_ASSIGNMENT`; lobby records the reported winner as an authoritative result |

`HeadlessMatchServer._attach_server_bots_for_match` already attaches
`ServerBotGameInput` + `PracticeFuzzPlayerBot` to any bot seat, including in a
mixed match, and `MatchSession.all_players_connected()` ignores bot seats, so a
human-vs-bot match starts as soon as the human joins. `MatchSession.is_bot_self_play()`
is true only when both seats are bots, so mixed matches take the normal
token-join and prompt path.

Ranked human-vs-bot challenges are client-hosted (`_assign_local_bot_match`), so
tournament rooms explicitly skip that branch. The supervised human-vs-bot path
is exercised by `-Tournament` and `-TournamentMultiRound` (see Verification).
Bot-vs-bot pairings wait in `_pending_tournament_bot_rooms` until a signed-in
client asks for `REQUEST_BOT_WORK` with `tournament_only`; that volunteer runs
the game locally and submits `SUBMIT_BOT_WORK_RESULT`. The lobby rebuilds the
`MatchSession` with the original bot lobby session ids and writes the result
with `server_mode = local_bot_host`, rated like any other tournament game. A
stalled worker is released and the pairing is offered again.

### Bot cleanup and restart

- Keep bot sessions for the whole tournament (a bot that advances needs its
  session for the next round). Remove them with `_remove_server_bot_session`
  when the tournament finishes or is cancelled, and when an entrant is
  disqualified/eliminated and will not play again.
- On lobby restart, recreate bot sessions for surviving bot entrants from the
  stored deck, then re-open the bracket. Bot sessions are not persisted by
  anything else.

## Round Engine

### Create and register

- `admin_create_tournament` writes a `draft` tournament and returns a snapshot.
- `open_registration` sets `status = registration` and
  `registration_closes_unix` (default now + 24h, editable).
- `register_tournament` requires a signed-in account, no duplicate entrant,
  capacity not exceeded, and (locked policy) a legal deck resolved through
  `_resolve_account_deck_submission`. Store the deck hash so re-validation at
  pairing can detect drift.
- Registration is the check-in for v1. A separate check-in window can be added
  later without changing the bracket model.

### Seed and start

- `seed`: order entrants by ranked points by default
  (`MatchHistoryStore.get_current_ranked_progress` for humans, bot-pool stars
  for bots), by `random`, or by an explicit list.
- Bracket size is the next power of two >= entrant count (capped at `size`).
  Seeds use the standard single-elimination order: the first half of the seed
  order fills the top half of the bracket, so seed 1 is at the top of the upper
  half and seed 2 is at the top of the lower half; they can only meet in the
  final. Empty slots become byes for the top seeds and are resolved as soon as
  both feeding matches are settled.
- `start` refuses unless every pairing has two decks available. It sets
  `status = live`, `round = 1`, and calls `_open_round`.

### `_open_round`

For each unresolved pairing in the round:

1. Resolve both entrants to lobby sessions. Humans: find the connected session
   by `account_id`; if offline, mark `waiting_for_players` and retry on a 5 s
   timer. Bots: reuse their stored session (recreate if missing).
2. If a human is in a non-match room, `_leave_room_for_session` first. If the
   human is in a match (`STATUS_IN_MATCH`), stay `waiting_for_players`; retry
   when `_on_match_closed` fires or on the timer.
3. Create the room with `_create_room_for_session(host_session_id, false,
   best_of)`, then set `room.tournament_id`, `room.tournament_match_key`, and
   `room.is_bot_self_play` for bot-vs-bot.
4. Submit both decks server-side with `room.submit_deck(...)` (locked policy:
   the stored submission; per-round: the round submission), then
   `room.set_ready(..., true)` for both.
5. Enqueue the room in the assignment queue rather than calling `_assign_match`
   immediately.

### Assignment queue

`TournamentRunner` keeps `pending_assignments: Array[room_id]` and a count of
tournament matches currently live. Each tick (1 s) it:

- drops rooms that no longer exist or are already in a match
- stops when `live_count >= tournament.max_concurrent_matches` (only `assigned`
  matches consume a slot; a prepared `room_open` pairing is still queued)
- stops when `match_supervisor.get_human_match_capacity_blocker()` is non-empty
  for a pairing that includes a human (log the blocker once per minute,
  mirroring `_log_bot_self_play_block`)
- prioritizes human pairings over bot-vs-bot pairings, so a full bracket does
  not starve humans waiting to play
- otherwise calls `_assign_match(room)` and marks the match `assigned`

If `_assign_match` fails (capacity, port exhaustion), keep the room and retry;
surface `last_create_match_error` to players only after ~30 s so a queue wait
does not look like an error.

### Result capture

`LobbyServer._on_match_closed` for a tournament room:

1. `final_status == finished`: read
   `match_history_store.get_match_entry(room.assigned_match_id)`. Match each
   `players[]` entry back to an entrant by `session_id` first (bot seats have an
   empty `account_id`), then by `account_id`. The entry with `result == "win"`
   is the winner. If the entry is missing (for example an in-process host that
   died before writing), fall back to the supervisor's last status file
   `series.wins` ordered by `match_session.player_session_ids`, then mark `void`
   if that is also unavailable.
2. Store `winner_entrant_id`, `score` (from the series snapshot when present),
   `reported_unix`, state `done`; propagate the winner into the next round slot.
3. Close the lobby room (`_close_room`) so it does not linger as a seek.
4. If every match in the round is `done`/`void` and no voids remain:
   `auto_advance` opens the next round after a short intermission
   (`INTERMISSION_SECONDS`, 90 s) so players can read the bracket and sideboard;
   otherwise wait for `admin_advance_tournament_round`.
5. Broadcast `tournament_snapshot` to every registered entrant and to any
   client currently viewing the bracket.

### Finish

When one entrant remains (human or bot), set `status = finished`, record
`finished_unix` and a `standings` list (1st, 2nd, and optionally
semifinalists), remove remaining bot sessions, and broadcast. Keep the file; do
not delete finished tournaments.

## Failure Handling

- **Player offline at pairing**: `waiting_for_players` until the round deadline.
  At the deadline, if exactly one side is online, award the match to the online
  player (`auto_forfeit_no_show`, default on) and log it. If both are offline,
  mark `void` and notify the admin. A bot never counts as offline.
- **Disconnect mid-match**: the existing 90 s reconnect window and 5 minute
  room membership apply. If the match server ends the game by forfeit, the
  normal finished path records a winner. If the supervisor abandons the match
  (`final_status == abandoned`), mark `void` and notify the admin.
- **Admin retry**: **Retry Void Matches** requeues eligible void pairings in the
  current round and resumes play. All matchup types are eligible. A pairing
  with an unavailable player waits under a fresh round deadline.
- **Bot match stalls**: a supervised bot match is abandoned after 45 s without a
  turn advance or 20 minutes overall (same limits as bot self-play). Mark the
  match `void` and notify the admin; do not silently award it.
- **Admin override**: `admin_report_tournament_result` sets the winner for a
  `void` or stuck match, appends to `admin_log`, and advances the bracket. Never
  allowed to rewrite a match the match server already reported.
- **Player in a public match**: wait, do not force-close their match. Add a
  visible "Your tournament match is waiting" notice in the lobby.
- **Lobby restart**: on `_ready`, load tournaments in `live`/`seeded` state.
  Recreate bot sessions for surviving bot entrants. After `start_server` has
  restored sessions and adopted still-running match runtimes, any match with a
  `server_match_id` not present in `match_supervisor.active_matches` is settled
  in this order: recover the authoritative result from `MatchHistoryStore` (a
  crash after the match server wrote the result still updates the bracket, and
  the run is not treated as an auto-award because the match server recorded
  it), otherwise mark `void` and let the admin resolve it. A `void` left by an
  older build is retried once by scanning recorded results for that
  `tournament_id` + bracket key. Registration deadlines are re-evaluated on
  load.
- **Admin disconnects**: the tournament keeps running; it is server state, not
  a client session. Admin actions can also be invoked from the dedicated
  server entry points (public methods on `LobbyServer`), matching how
  `seed_bot_league` etc. are already callable.

## Capacity And Scheduling

Production is 2 vCPU with `OTHERGODS_MAX_HUMAN_MATCHES=6`. Each pairing consumes
one dedicated match process:

- human vs human and human vs bot count against the human match cap
  (`create_match` gates on `not session.is_bot_self_play()`)
- bot vs bot does not count against the human cap, but still consumes a process
  and CPU, so the tournament queue counts it too

Bracket math:

- 4-player bracket: 2 matches per round, one wave.
- 8-player bracket: 4 matches per round, one wave (leaves 2 slots for public
  play).
- 16-player bracket: 8 matches in round one, two waves at four concurrent matches.
- 32-player bracket: 16 matches in round one, four waves at four concurrent matches.
- 64-player bracket: 32 matches in round one, eight waves at four concurrent matches.

Defaults: `max_concurrent_matches = min(4, supervisor_max - 1)` (so 4 on the
production box, leaving 2 slots for public play). Warn in the admin panel when
`size / 2 > 2 * max_concurrent_matches`, because that round will serialize and
the event will run long. Ordinary background bot self-play sheds itself when
human matches start (`_maintain_bot_self_play`). Tournament bot-vs-bot sessions
carry `tournament_id` and are treated as foreground bracket work, so the shedder
never closes a tournament match to make room for a human match.

Do not launch a whole round at once on a small box: the assignment queue is the
safety valve. Ready pairings in the assignment queue can wait through waves.
The round deadline still applies to pairings waiting for missing entrants
(default 20 min Bo1 / 45 min Bo3, admin editable).

## Client UI

Implemented in `scripts/ui/TournamentPanel.gd` and wired from
`scripts/Other/MainMenu.gd`. The main menu has a `Tournaments` button that opens
a full-screen view with `Back` and `Refresh` buttons. The tournament list sits
beside the tabs on wide displays. Long lists and brackets scroll within their
own areas.
The panel uses the existing `LobbyClient` tournament API and signals.

Player side:

- Tournament list with status, size, round, entrant/bot count, and your entrant
  status. Selecting a row requests that bracket snapshot.
- Deck option populated from the saved account decks already fetched by
  `request_account_decks`; `Register` and `Leave` call `register_tournament`
  and `unregister_tournament`.
- `Play & Watch` shows the connected bracket, public rank badges, match status,
  scores, and the champion. Select an entrant to follow their path, or use
  `Live · Watch` on a live match card. `Entrants` shows the roster and remaining seats.
- `Watch Match` on a match with a live lobby room uses the existing
  `OBSERVE_ROOM` spectator path. Bracket snapshots expose `lobby_room_id` for
  this.
- The normal `MATCH_ASSIGNED` flow takes over for your own bracket match; the
  match info still carries the round label.

Admin side (visible only when `lobby_client.can_run_tournaments`):

- Create controls: name, 4/8/16/32/64 size, Bo1/Bo3, locked/per-round deck policy,
  auto-advance, and concurrency.
- `Entrants` can add an account by public username using its preferred legal
  saved deck or another legal saved deck on that account. The player can be
  offline when added.
- Switch between `Players` and `Bots` to search and add entrants from the
  tournament's Bo1 or Bo3 ladder. Admins can also generate bots with an
  optional god restriction or fill the remaining seats with generated bots.
- Before the bracket starts, select a user or bot in the roster and choose
  `Remove` beside the roster heading.
- `Seeding` shows the seed order beside a bracket with connected rounds. Drag
  a first-round entrant onto another to swap seeds, or enter a seed number
  and choose `Move Selected`. `Save Seeding`
  applies the displayed order before the bracket starts.
- `Run Bracket` has `Cancel Tournament` and lets admins expand to a larger
  size before play starts. Expansion retains the roster and saved seeds and
  requires a lobby that advertises expansion support.
- Status controls: Open Registration, Set Seeding, Start, Pause, Resume, and
  Advance Round.
- Result override: pick a match key and winner entrant for unresolved matches;
  admin overrides remain audited on the server.

The admin flag is cosmetic only. Every mutation is still authorized by
`LobbyServer._is_admin_account`.

## Security And Fairness

- Every mutation is gated server-side by `_is_admin_account`; the client flag is
  cosmetic only.
- Results only come from the match server's result file; no client-reported
  winners. Admin overrides are allowed but audited in `admin_log`.
- Tournament matches are `is_ranked = true` and forced onto the dedicated /
  in-process supervisor path (never player-hosted), so no client holds match
  authority. This matters most for human-vs-bot: the human must not run the
  bot's brain locally. Every tournament game is a rated ladder game, including
  bot-vs-bot; an admin result override changes the bracket only and does not
  rewrite an already-recorded ladder result.
- Bots are server-controlled seats; a human cannot pick or modify a bot's deck
  after the bracket is seeded.
- Deck legality is re-checked when the pairing room is created, not only at
  registration.
- One registration per account; entrants must be signed-in accounts (guests are
  already disabled). Bots are added only by an admin.
- Spectators are allowed; note that live spectating can be used for stream
  sniping. If that matters, add a per-tournament `spectator_delay` later (the
  broadcaster would need a delayed snapshot queue).

## Build Order

1. **Model + store + protocol skeleton** (`Tournament.gd`,
   `TournamentStore.gd`, protocol constants, `validate_request` cases,
   `can_run_tournaments` capability). No behavior change.
   *Done when*: a smoke can create/save/load a bracket JSON and an admin sees
   the capability flag.
2. **Admin CRUD handlers** (create/update/status/list/snapshot). No matches yet.
   *Done when*: two clients see the same tournament list and bracket.
3. **Registration + deck resolution** (extract
   `_resolve_account_deck_submission`, locked policy, unregister, deadlines,
   bot entrants with decks). No matches yet.
   *Done when*: a human registers with a saved deck and an admin adds two bots,
   all visible with valid deck hashes.
4. **Supervised bot-match proof (slice 4a)**: force a single human-vs-bot room
   through `create_match` (no local-bot branch) and confirm the server bot
   plays, the human can win, and a result file lands. This de-risks the whole
   bot path before the bracket depends on it.
5. **Round engine** (`TournamentRunner`: pairing, room creation, assignment
   queue, tournament result recording hook, `_on_match_closed` integration,
   stale-seek/player-host/join exclusions, bot session lifecycle).
   *Done when*: a 4-entrant bracket with one bot plays round 1 through the
   normal match flow and the winner advances without admin input.
6. **Client UI** (`TournamentPanel.gd`, player list/register/bracket/watch and
   admin create/seed/start/bot/status/override controls, main-menu Tournaments
   button).
   *Done when*: a full 4-entrant event with a bot runs from the client with no
   console commands.
7. **Hardening** (restart resume, bot session recreation, no-show auto-forfeit,
   admin override, audit log, capacity warnings, 8-entrant run, bot-vs-bot
   match).

## Verification

- `scripts/tmp/run_lobby_smoke.ps1` for the existing lobby flow after each
  slice (no new probe scripts).
- `scripts/tmp/run_lobby_smoke.ps1 -Tournament` proves the supervised
  2-entrant final: one generated admin/human account registers with a locked
  deck, a server-owned bot is added, `start` emits `match_assigned` with
  `dedicated_headless` + bot-seat metadata, the client seat is driven over the
  real match socket, and the authoritative result file records
  `tournament_id`, `r1m1`, `server_mode = dedicated_headless`, `has_bot = true`,
  `is_bot_self_play = false`, and `advances_rank = true`. The lobby snapshot
  simultaneously reports `finished` with the bot champion and a `done` final
  match. After the client panel was added, this run passed again as
  `LDVNF3SK` / `match_YPE6H6XP` with
  `HOST_RESULT: PASS:tournament_supervised_human_bot` and
  `TOURNAMENT_RESULT_FILE: PASS`, confirming the panel loads in the client
  scene without parse/runtime errors.
- `scripts/tmp/run_lobby_smoke.ps1 -TournamentMultiRound` proves the full 4-entrant
  auto-advancing bracket: three server-owned bots fill the field, the generated
  admin/human account registers, and all three bracket matches (`r1m1`, `r1m2`,
  `r2m1`) finish through supervised match servers. Passing run `HYJCUCMJ` recorded
  `match_CEHVXSMH` (human vs bot, `is_bot_self_play = false`), `match_B3EL2JED`
  and `match_RDJYABGA` (bot vs bot, `is_bot_self_play = true`). Every result has
  `server_mode = dedicated_headless`, `has_bot = true`, and the correct
  `tournament_match_key`; the human-involving game has `advances_rank = true`
  and the bot-vs-bot games record bot ladder results. The final winner matches
  the bracket champion. This covers multi-round and bot-vs-bot authority. The same smoke
  run instantiates `TournamentPanel` in the client scene, so parse/runtime
  startup errors in the panel are caught, but it does not click every UI
  button.
- Two-window manual run on the local lobby: admin creates a 4-entrant Bo1,
  one account registers, admin adds a bot, admin starts, human gets
  `MATCH_ASSIGNED` and plays the server bot, bracket advances, champion
  recorded. Repeat with Bo3 to confirm the series path and with one player
  offline to confirm the no-show path.
- Bot-vs-bot bracket match is covered by `-TournamentMultiRound`; on a real
  server, repeat with Bo3 to confirm sideboards and the longer self-play path.
- Capacity test on the production-like limit (`OTHERGODS_MAX_HUMAN_MATCHES=2`):
  an 8-entrant round must queue, not fail.
- Restart test: start a tournament with a bot entrant, kill the lobby
  mid-round, restart; the bracket must load, bot sessions must be recreated,
  and the in-flight match must be marked `void` for admin resolution.

## Open Decisions

1. Deck policy: locked single deck (recommended for v1) or per-round decks?
2. Should tournament results appear on player profiles (a "Tournament" tab) or
   stay bracket-only for now?
3. Should admins be allowed to play in their own tournaments (audited), or
   should the organizer be blocked from entering?
4. Auto-advance between rounds (recommended) or manual "Advance round" only?
5. Bot entrants: fresh random decks per bot (recommended, simplest), specific
   ladder bots by list id, or a fixed admin-supplied field of bot decks?
