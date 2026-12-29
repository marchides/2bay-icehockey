# 2 Bays Ice Hockey League — Arcade Edition

> **Polish build for review (29 December 2026).** This branch builds on the multiplayer v2 touch-picker source and includes a complete, matching browser export in `arcade/`. Live and main are unchanged. Two-device play still uses protocol 2 and the same relay. Physical phone, gamepad and real-browser testing is outstanding.

**Set in Melbourne's south east.**

*Middle Corral Presents — A Montaigne Kubasek Game.*

An original retro-style ice hockey game set in a fictional league between Port Phillip Bay and Western Port, Victoria, Australia. Choose an amateur club, build a season, and take to the ice in fast-paced arcade hockey.

| League | Game |
| --- | --- |
| 55 fictional clubs across three areas | 5-on-5 plus goalies, optional classic 3-on-3 |
| 330 local rostered players plus match reserves, with common Australian last names | 1–4 local human players; CPU-controlled opponents |
| 20 custom player slots | Exhibition, Season, Quick Cup and Infernal Cup |
| 672 × 270 arenas, 480 × 270 view | Godot 4.4.1 / GDScript / WebGL 2 |

## Contents

- [Play](#play)
- [Game modes](#game-modes)
- [Controls](#controls)
- [Gameplay](#gameplay)
- [Options and saved progress](#options-and-saved-progress)
- [The league — all 55 clubs](#the-league--all-55-clubs)
- [Development and testing](#development-and-testing)
- [Project structure](#project-structure)
- [Credits](#credits)

## Play

### Web edition

The rink is 40% wider to give five-on-five play more passing lanes. The camera follows the puck horizontally, keeping the skaters at their original scale. When a human-controlled skater leaves the picture, a coloured **P1–P4** arrow at the edge shows which way to skate to find them. The arrows follow each player's position up and down the ice and stack when teammates overlap. Replays follow the recorded camera, face-offs recenter it and shootouts frame the attacking net.

Regular fixtures select the home club’s regional venue: **Frankston Rink** (all eight Frankston clubs), **Cranbourne Rink** (all 12 Casey clubs), **Mornington Rink** (24 Peninsula clubs), or **Sorrento Rink** (Blairgowrie, Boneo, Cape Schanck, Capel Sound, Fingal, Portsea, Rosebud, Rye, Sorrento, St Andrews Beach and Tootgarook). Each has its own ice colours, animated crowd, venue signage and local motifs. League standings and play geometry stay unchanged, and fantasy campaign matches retain their separate realms.

All 55 clubs have their own colours and crests. The home badge appears under the ice at centre. Home sweaters carry the team colours and visiting teams wear light sweaters with club trim.

The complete browser build is in `arcade/`, with its customized opening shell.

1. Clone the repository:

   ```sh
   git clone -b claude/polish-ice-hockey-q184lt https://github.com/marchides/2bay-icehockey.git
   cd 2bay-icehockey
   ```

2. Start a local HTTP server from the repository root:

   ```sh
   python3 -m http.server 3939 --bind 127.0.0.1
   ```

3. Open [http://localhost:3939/arcade/](http://localhost:3939/arcade/) in a WebGL 2-capable browser.

Do not open the HTML file directly using a `file://` URL. Keep the HTML, JavaScript, WASM, PCK and related files together in `arcade/`.

The picture fills the window. Whole-number scaling is kept when it wastes little of the screen, so pixels stay square on common desktop sizes.

### Play on your home network

On a trusted home network, run the server bound to your computer's LAN address rather than loopback:

```sh
python3 -m http.server 3939 --bind YOUR_LAN_IP
```

Substitute your computer's actual local network IP and visit `http://YOUR_LAN_IP:3939/arcade/` from another device. Permit the port only on your trusted local network; do not expose this development server to the internet.

On phones, open [the HTTPS game](https://middleroad.au/2bays/) in a WebGL 2 browser. Landscape gives the largest view of the ice. Touch controls also work in portrait. A LAN address served over plain HTTP may be rejected by browsers that require a secure context.

### Native development edition

Install Godot Engine 4.4.1 separately, import `project.godot` in Godot's Project Manager and run the project. The source is kept independently of the browser export. The opening credit sequence lives in the web shell.

## Game modes

| Mode | Description |
| --- | --- |
| **Exhibition** | Choose any home and away club, set player assignments and difficulty, and play a single match. |
| **Season** | Manage one to four clubs through a 55-club competition, standings and knockout finals. Unmanaged fixtures are simulated automatically. |
| **Quick Cup** | Choose a club and compete in a 16-team single-elimination tournament. The other clubs are randomly selected; the cup is temporary and does not overwrite your saved season. |
| **Create a Player** | Create up to 20 players, choose a name, number, position (C, LW, RW, LD, RD or G) and club. Each club can have up to three custom skaters and one custom goalie. |
| **Options** | Configure difficulty, period duration, season length, finals size, screen and accessibility effects, vibration, audio, keyboard bindings and player devices. |
| **How to Play** | In-game controls and gameplay tips. |

### Local multiplayer

There are four independently configurable local player slots. In **Options → Player controls**, select a player row to choose Keyboard 1, Keyboard 2, Gamepad 1–4, or Off (P2–P4); Touch is available for P1 on touchscreen devices. Gamepads are numbered in connection order and a device can belong to only one slot. Choosing a device already assigned swaps those two assignments where possible; browsing the chooser makes no changes. Defaults are keyboard 1 and 2 plus the first two gamepads on desktop, or touch P1 on mobile. Assignments persist with the existing save; reconnecting a controller does not release another player's held controls. While the assignments are still the defaults, pressing A or Start on a gamepad in the menus makes it P1, and a laptop with a touchscreen starts on the keyboard and changes to touch when the screen is touched during a match.

Use the lineup screen to assign players to either team, with up to two humans on each side. Unassigned skaters are CPU-controlled. F1–F4 cycle local slots during a match; Start on an assigned but not participating gamepad joins, and Start on a participating gamepad pauses. Campaign opponents must remain CPU-controlled. This is local/couch multiplayer on one device, not two-device networking or internet matchmaking.

### Season and finals

- Default season: 14 games per club, balanced home and away.
- Seasons can be configured from 8 to 22 games per club, in steps of two.
- The standings are grouped by Frankston, Mornington Peninsula and Casey.
- Clubs are ranked by wins, goal difference and goals scored.
- Finals contain 8 or 16 clubs, with each area leader guaranteed a place.
- Knockout rounds continue until a champion is crowned.
- Season progress is automatically saved between fixtures.

### Story Mode — The Infernal Cup

Choose **Story mode** and **New campaign** to enter with any of the 55 local clubs. The campaign takes you through sixteen opponents, four realms and illustrated between-match scenes. Win to proceed, or replay the same opponent after a loss. Ordinary hockey controls, rules, injuries, goaltending, penalties, periods and shootouts still apply; the fantasy teams have separate artwork and different mixes of the existing player ratings.

- Savage Wilds: Goblin Geargrinders, Orc Iron Outlaws, Ogre Overkill, Feral Fangpack.
- Frozen Dead: Revenant Reckoning, Bonebreak Battalion, Ice Demon Impalers, Death Knight Doombringers.
- Abyssal League: Imp Inferno, Hell Knight Hellfire, Void Wraiths, Stone Demon Smashers.
- Infernal Throne: Bloodwing Berserkers, Abyssal Assault, The Eternal Guard, The Infernal Kings.

The campaign auto-saves before entering matches and after a result in the separate versioned `user://bays_infernal_v1.json` file. Continuing a match abandoned before full time restarts that fixture rather than restoring its mid-match clock. The local league save, custom players and normal fixtures are not modified. A new campaign asks for confirmation before replacing an existing one. **Play match** competes against CPU fantasy opponents, with a second home-side player able to join via the usual F-key control. The secret Alien Abductors and Orbital Arena assets are prepared but remain locked, including after the campaign ending.

The 39 story scenes are authored in `data/infernal_story.json` with three further locked scenes reserved for the secret team. Their dialogue and scene art remain separate from regular team data. Test runners use a separate campaign fixture file; `tools/check-infernal-web.cjs` is an optional exported-web regression using an isolated localhost browser profile.

## Controls

### During a match

| Action | Keyboard 1 | Keyboard 2 | Gamepad |
| --- | --- | --- | --- |
| Move / aim | W A S D | Arrow keys | Left stick / D-pad |
| Shoot | Space | K | A |
| Pass | E | J | X |
| Body check | Q | L | B |
| Deke | F | I | Y |
| Turbo | Shift | O | Right bumper |
| Switch skater | Tab | U | Left bumper |
| Pull / return goalie | G | P | Back / Select |
| Challenge on a hit | Shift + Q | O + L | Right bumper + B |
| Decline a fight / punch during a bout | Space | K | A |
| Guard during a bout | E | J | X |
| Dodge during a bout | F | I | Y |
| Pause | Esc | Esc | Start |

- Hold the shoot button to charge, aim up or down, and release to shoot.
- Hold shoot as a pass arrives to attempt a one-timer.
- Deke to evade a body check. Release turbo to recover stamina.
- F1–F4 cycle available local player slots during a match.
- The ring under a skater shows who you control. With the puck, a second ring marks who a pass would reach; without it, the ring marks who Swap would pick.
- Enter or the gamepad A button advances applicable replay, intermission or results screens.

Both keyboard layouts can be rebound under **Options → Keyboard bindings** and assigned to any slot under **Options → Player controls**.

### Touch controls

Touch is the default P1 device on phones and tablets; choose it again in Player controls if you switched to a gamepad. Tap a club to select it and use the bottom navigation strip to change area or scroll the list. Put P1 on the side you want to play, then tap **Drop the puck**. The left stick controls movement and aim. On the right, hold **Shoot** and release, or tap **Pass**, **Hit**, **Deke** or **Swap**. Hold **Turbo** while skating. Use **Pull** or **Back** to change goalies, **II** to pause and **Next** to advance. Touch input controls P1 and supports simultaneous fingers. Buttons that do nothing at that moment are dimmed, and the ring around **Shoot** fills as the shot charges. The buttons change to **Opt Out** during a challenge and **Punch**, **Guard** and **Dodge** during a fight.

### Menu navigation

Use arrow keys, WASD, mouse, or gamepad D-pad. Enter / gamepad A selects; Esc / gamepad B goes back. In the club browser, use left/right for the area, Shift and a letter to jump to club names and Tab / gamepad X to randomize the selection. When starting a season, press R / gamepad Y to start after selecting at least one club.

## Gameplay

- Five skaters and a goalie per team. Classic three-on-three is available under Options. Both formats use arcade rules with no icing or offside.
- Three regulation periods, two minutes each by default.
- Tied matches move to one minute of sudden-death overtime and then a shootout if required.
- Wrist shots, charged shots, passing, one-timers, body checks, dekes, saves and puck steals.
- Three unanswered goals activate Fever mode, boosting the streaking team's play.
- Goal banners with scorer and assists, a goal horn and lamp, and skippable replays that finish in slow motion.
- Period breaks with an ice resurfacer, and a results page with every goal, the three stars and match statistics.
- Effects that never touch the match's own random numbers, so a match plays out the same with them on or off.
- CPU opponents with Rookie, Pro and Legend difficulty settings.

### Checks, penalties and fights

- The referee calls interference on hits away from the puck, boarding and some checks from behind. A minor costs 20 seconds of live play. The box shows the shirt number and time left. Pause for the offence. Two skaters per team can be in the box in 5v5, one in 3v3.
- A team advantage triggers a power play and a penalty kill. A power-play goal ends one opposing minor. A short-handed goal does not. Penalty clocks stop during whistles, fights, breaks and pauses, and carry into the next period.
- Hold Turbo while landing a check to challenge an opponent. Repeated heavy contact also triggers a challenge. There is a cooldown between offers, and both sides need room in the box.
- Either fighter can press their own **Shoot** control during the **two-second** countdown to cancel the bout. A separate foul on the hit can still be called. If the bout goes ahead, that foul's 20-second minor is served as well when the box has room. If neither declines, tap Shoot to punch, hold Pass to guard or tap Deke to dodge. An uncontrolled teammate's fight goes to a local player on that side if available.
- A knockout or the lower health bar after eight seconds decides the loser. Checking and remaining skating stamina break a tie. Both skaters serve **30 seconds** regardless of goals. The loser misses the rest of this match, including any shootout. A reserve fills the vacancy after the penalty. Injuries do not carry into the next fixture.
- Pulling the goalie adds one skater and leaves the net exposed. Use the same control to bring the goalie back. Goalies return after goals, at period starts and for shootouts. A CPU team trailing by one may pull its goalie late in the third.
- A heavy hit or powerful shot can snap a stick. The skater drops the puck and cannot take possession until a replacement arrives after four seconds of play or at the next faceoff. Switch to another skater to stay involved.

### Sound effects

The 46 effects in `audio/sfx/` are synthesised by `tools/generate-sfx.py` from noise and oscillators, with no samples. Run the tool again to rebuild them, or with `--check` to confirm the files match. Shots, passes and board hits have several takes each, sounds sit left or right of the picture, and the crowd rises with chances, hits and goals.

### Background music

The web opening credits wait for the imported menu track to load before fading in, with a loading indicator while the game starts. If the soundtrack is unavailable, the game continues rather than getting stuck. The supplied menu track loops continuously across all menus and stops at the beginning of a match. Match music is chosen randomly for each match (avoiding an immediate repeat when multiple tracks exist) and loops until the match ends or the player exits. The four supplied match tracks are included in the playlist. Music volume is independently adjustable in **Options**. Pausing ducks match music to 15% of its selected level and restores the level on resume. Browsers may require the first tap or keystroke before sound is audible.

## Options and saved progress

| Setting | Available values |
| --- | --- |
| Difficulty | Rookie / Pro / Legend |
| Period duration | 1–5 minutes |
| Season games | 8–22, in increments of 2 |
| Finals clubs | 8 or 16 |
| Reduce shake / flashing | Toggle each independently |
| Full screen | On / off |
| Vibration | On / off, for phones and gamepads |
| Sound | On / off (master mute) |
| Sound effects | 0–100%, default 80% |
| Menu music | 0–100%, default 55% |
| Match music | 0–100%, default 20% |
| Keyboard bindings | Remappable, including both goalie keys |
| Skaters per side | 5 (default) or 3 |

Settings, season state and custom players are saved locally by Godot using `user://bays_arcade_v2.json`. Browser storage is specific to the browser and site origin; clearing site data can remove progress. The test runner uses a separate test save. There is no account synchronization. Existing 53-club seasons can finish unchanged; newly created seasons include all 55 clubs.

## The league — all 55 clubs

The following club names come directly from `data/teams.json`. Club identities and players are fictional.

### Frankston (8)

- Carrum Downs Corsairs
- Frankston Phantoms
- Karingal Kestrels
- Langwarrin Lightning
- Sandhurst Stormtroopers
- Seaford Silver Bullets
- Skye Screamers
- The Pines Punishers

### Mornington Peninsula (35)

- Arthurs Seat Summiteers
- Balnarring Battleships
- Baxter Box Cutters
- Bittern Bandits
- Blairgowrie Barracudas
- Boneo Bonecrushers
- Cape Schanck Captains
- Capel Sound Sonic Boomers
- Crib Point Commandos
- Dromana Drakes
- Fingal Flame
- Flinders Foxtrot
- Hastings Harbourcats
- Main Ridge Mustangs
- McCrae Firecrackers
- Merricks Meteors
- Moorooduc Magma
- Mornington Moneybags
- Mount Eliza Magnum
- Mount Martha Mad Dogs
- Pearcedale Panthers
- Point Leo Lionhearts
- Portsea Prophets
- Red Hill Hilltoppers
- Rosebud Riotiers
- Rye Roosters
- Safety Beach Sharks
- Shoreham Stallions
- Somers Serpents
- Somerville Sunshine
- Sorrento Snipers
- St Andrews Beach Saints
- Tootgarook Twisters
- Tuerong Tankers
- Tyabb Trojans

### Casey (12)

- Botanic Ridge Roulettes
- Cranbourne Crocodiles
- Clyde Clydesdales
- Devon Meadows Mavericks
- Junction Village Jaguars
- Lynbrook Lyrebirds
- Lyndhurst Legion
- Blind Bight Blackout
- Cannons Creek Clawhammers
- Tooradin Terror
- Warneet Warthogs
- Brompton Brave

## Development and testing

### Requirements

- Git
- Godot 4.4.1 stable (GL Compatibility renderer)
- Python 3 for the example local web server
- Matching Godot export templates if rebuilding the browser version
- Node.js and ImageMagick only if regenerating revised artwork

### Run and validate

From the repository root:

```sh
godot --headless --path . --import
godot --headless --path . res://src/scenes/test_runner.tscn
godot --path .
```

Use the installed Godot executable name or its absolute path if it is not available as `godot`.

The number of checks varies with simulated match length. The headless runner covers

- Game data, league scheduling, home/away balance and finals qualification
- Menu flow, player creation, season save/resume and rejection of damaged saves
- Separation of local player inputs, passing, aiming and puck collision boundaries
- Pause, replays, Fever mode, sudden death and shootout logic
- Five-on-five and classic rosters, empty-net goals, goalie return and playable reserves
- Fight opt-outs for either side, punches, guards, dodges, match injuries and shootout exclusions
- Minor and fighting penalties, scoring during a power play, penalty clocks and replacement sticks
- Independent touch contacts, mobile opt-out and goalie toggles
- Event sounds, goal credits, three stars, replays, device defaults and safe reading of saved options
- Three completed CPU-versus-CPU matches with bounded puck and save statistics

### Rebuild the arcade pack

Use Godot 4.4.1 and its matching Web export templates. The following recreates the pack while preserving the customized opening shell and shared WASM/runtime assets:

```sh
godot --headless --path . --import
godot --headless --path . --export-pack Web arcade/index.pck
python3 - <<'PYTHON'
from pathlib import Path
import re
p = Path('arcade/index.html')
s, n = re.subn(r'("index.pck"\s*:\s*)\d+', lambda m: m[1] + str(Path('arcade/index.pck').stat().st_size), p.read_text())
assert n == 1
p.write_text(s)
PYTHON
sha256sum arcade/index.html arcade/index.pck
godot --headless --path . res://src/scenes/test_runner.tscn
godot --headless --path . res://src/scenes/net_pause_regression.tscn
python3 tools/room-relay/test_relay.py
```

The hockey checks run in the editor and in the web engine. This revision passes 8,866 game checks, 16 pause checks and 41 relay checks, and a two-device match through the relay. Snapshots now carry optional extras (events, goal log, stars, replay slow motion). The relay needs no change, and an older protocol 2 client ignores them. Physical Android/iPhone networking is not yet verified.

### Rebuild a standard Web export

Install the matching Web export templates in Godot. Run:

```sh
mkdir -p build/web
godot --headless --path . --export-release Web build/web/index.html
```

The checked-in `arcade/index.html` is a customized web shell with an animated opening. A standard export does not automatically recreate that shell. Preserve or reintegrate its opening code when replacing the shipped web build, and ensure the loader's PCK and WASM file sizes match any replacement files. Do not overwrite the playable `arcade/` export with an untested export.

### Regenerate revised artwork

```sh
node tools/generate-ice-art.cjs
```

Run from the repository root with Node.js and ImageMagick (`magick`) available. This reads the rink width from `src/scenes/ice.gd` and rebuilds the arena backgrounds, fans, scrolling strips, crests and 20 skater and goalie frames per uniform. Update `colors`, `pattern` and `symbol` in `data/teams.json` to change a club's look. To regenerate only regional ice and crowd assets without touching club kits, branding or cover art, run `node tools/generate-ice-art.cjs --regional-rinks-only`. To rebuild just the badges, run `node tools/refresh-crest-monograms.cjs`. Each badge pairs the club and nickname initials with a pixel emblem.

## Project structure

```text
2bay-icehockey/
├── arcade/                Complete browser build with its opening shell
├── art/                   Pixel-art sprites, arenas, crests and bitmap type
├── audio/                 Supplied music tracks, and synthesised effects in sfx/
├── data/
│   ├── config.json         League, game and audio defaults
│   ├── music.json          Menu track and randomized match playlist
│   ├── league.json         Area and club organization
│   ├── teams.json          55 club definitions, colors, patterns and names
│   └── players.json        330 player definitions
├── src/
│   ├── autoload/           Game data, audio, pixel renderer, input, season
│   └── scenes/             Menus, match, rink, skaters, puck and tests
├── tools/
│   ├── generate-ice-art.cjs
│   ├── generate-sfx.py     Rink sounds, synthesised
│   ├── player-names/       Where the players' last names come from, and the tool that assigns them
│   └── room-relay/         Two-device room server and its tests
├── project.godot           Godot editor project
├── export_presets.cfg      Portable Web export preset
└── CREDITS.md              Attribution
```

## Credits

**Middle Corral Presents**  
**A Montaigne Kubasek Game**

Original fictional game setting, artwork and game content. The project uses [Godot Engine](https://godotengine.org/), distributed under the MIT licence. See [CREDITS.md](CREDITS.md) for project and engine attribution.

All clubs, players and league identities in the game are fictional; the place names refer to real locations across Melbourne's south east. Branding in the game does not imply official affiliation with a real sports league. No separate game source-code licence has been specified in the repository.

### Legacy standalone HTML edition

`legacy/index.html` is the independent Peninsula Cup single-player 3v3 edition, served at the local site's root. It is not the Godot arcade export (`arcade/`). Its P1 controller selector supports standard gamepads; it does not provide multi-device multiplayer. Keep releases and save data separate.

### Hidden God Mode
Press **G** on the main title screen. Enter toggles super skating (+20% speed after the rating boost), power shots (+18% shot speed), elite passing and puck control, maximum checking, super goalie, and infinite stamina for Player 1's team. An all-boosts switch and Reset are available. These session-only boosts work in single-device Exhibition and God Mode story practice, not normal Season, Quick Cup or saved Infernal Cup progress. Choose **Jump to any story stage**, then any of the 16 opponents (pre-match, match, victory or retry), opening or ending, and any local club. Practice uses an in-memory campaign; leaving it restores the real campaign unchanged. The Alien Abductors stay locked.

### Two-device multiplayer (private review)

This feature is currently a separate LAN review build; the established public Arcade release is unchanged. Pick **Multiplayer → Host Match**, choose two clubs and **Versus** (opposing sides) or **Co-op** (both home), then create a six-character room. On a second device, select **Join Match**, enter the code and let the host start. Use the local P1 keyboard, gamepad or touchscreen controls on each device; the guest controls the match's P2 slot. Both screens show the host-authoritative scoreboard, clock, players, puck, hockey rules and result. Pause/resume is shared; loss of guest focus or stale input pauses play, never resumes it, and clears guest charge. Only an explicit Resume restarts it. The revised review clients and relay must be updated together. An interrupted connection freezes the game and returns the players to the lobby on exit; it does not silently recompute a result. This is an exhibition only and does not change the season or Infernal Cup saves.

Transport is a bounded WebSocket room relay and 20Hz render snapshots with 30Hz guest input; it does not transmit music, persist rooms, or perform simulation on the guest. The relay is deliberately restricted to loopback and is reached through a private LAN HTTPS/WSS reverse proxy for phone testing. See `tools/room-relay/README.md` for relay startup and tests. For a local developer web preview, serve `arcade/` on loopback and append `?relay=ws://127.0.0.1:39740/ws`; only loopback-to-loopback overrides are allowed. A native developer build can use the `BAYS_RELAY` environment variable. This reconciled protocol-v2 candidate is not deployed. For a future approved LAN preview, use a separate `/HockeyLabV2/` static and relay route; existing `/HockeyLab/` stays untouched. Version 2 requires explicit protocol negotiation when creating or joining rooms, and rejects old clients. God Mode buffs are ignored during network matches; local session toggles are retained. No direct Bluetooth, public matchmaking, mid-match reconnection, or physical-phone latency claim is made. On the private review network, both phones must have HTTPS access to the same relay. An offline hotspot without relay access is not yet supported.

The separate legacy HTML Peninsula Cup remains a single-player game. The new multiplayer mode is in the Godot Arcade edition only.
