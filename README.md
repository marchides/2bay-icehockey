# 2 Bays Ice Hockey League — Arcade Edition

**Set in Melbourne's south east.**

*Middle Corral Presents — A Montaigne Kubasek Game.*

An original retro-style ice hockey game set in a fictional league between Port Phillip Bay and Western Port, Victoria, Australia. Choose an amateur club, build a season, and take to the ice in fast-paced arcade hockey.

| League | Game |
| --- | --- |
| 53 fictional clubs across three areas | 3-on-3 skaters plus a goalie per side |
| 318 fictional players | 1–4 local human players; CPU-controlled opponents |
| 20 custom player slots | Exhibition, Season and Quick Cup |
| 480 × 270 pixel-art presentation | Godot 4.4.1 / GDScript / WebGL 2 |

## Contents

- [Play](#play)
- [Game modes](#game-modes)
- [Controls](#controls)
- [Gameplay](#gameplay)
- [Options and saved progress](#options-and-saved-progress)
- [The league — all 53 clubs](#the-league--all-53-clubs)
- [Development and testing](#development-and-testing)
- [Project structure](#project-structure)
- [Credits](#credits)

## Play

### Web edition

The complete browser export is committed in `arcade/`. It includes the opening credits and the latest pixel-art rinks, animated crowds, scrolling rink-side **middleroad.au** and **paddock.au** branding, uniforms and crests.

1. Clone the repository:

   ```sh
   git clone https://github.com/marchides/2bay-icehockey.git
   cd 2bay-icehockey
   ```

2. From the repository root, start a local HTTP server:

   ```sh
   python3 -m http.server 3939 --bind 127.0.0.1
   ```

3. Open [http://localhost:3939/arcade/](http://localhost:3939/arcade/) in a WebGL 2-capable browser.

Do not open the HTML file directly using a `file://` URL. Keep the HTML, JavaScript, WASM, PCK and related files together in `arcade/`.

### Play on your home network

On a trusted home network, run the server bound to your computer's LAN address rather than loopback:

```sh
python3 -m http.server 3939 --bind YOUR_LAN_IP
```

Substitute your computer's actual local network IP and visit `http://YOUR_LAN_IP:3939/arcade/` from another device. Permit the port only on your trusted local network; do not expose this development server to the internet.

The web build supports browser and gamepad input. Touch devices can access the game and interact with menus where the browser maps touch to pointer input; use a compatible keyboard or gamepad for the full match controls. Dedicated on-screen match controls are not documented in this build.

### Native development edition

Install Godot Engine 4.4.1 separately, import `project.godot` in Godot's Project Manager and run the project. The source is kept independently of the browser export. The opening credit sequence lives in the web shell.

## Game modes

| Mode | Description |
| --- | --- |
| **Exhibition** | Choose any home and away club, set player assignments and difficulty, and play a single match. |
| **Season** | Manage one to four clubs through a 53-club competition, standings and knockout finals. Unmanaged fixtures are simulated automatically. |
| **Quick Cup** | Choose a club and compete in a 16-team single-elimination tournament. The other clubs are randomly selected; the cup is temporary and does not overwrite your saved season. |
| **Create a Player** | Create up to 20 players, choose a name, number, position (C, LW, RW, LD, RD or G) and club. Each club can have up to three custom skaters and one custom goalie. |
| **Options** | Configure difficulty, period duration, season length, finals size, accessibility effects, audio and keyboard bindings. |
| **How to Play** | In-game controls and gameplay tips. |

### Local multiplayer

There are four player slots: two keyboard control layouts and additional gamepad slots. Assign players to either team on the lineup screen, with up to two humans on each side. Unassigned skaters are controlled by CPU AI. Players can also join or change sides during a match with F1–F4. This is local/couch multiplayer, not internet matchmaking.

### Season and finals

- Default season: 14 games per club, balanced home and away.
- Seasons can be configured from 8 to 22 games per club, in steps of two.
- The standings are grouped by Frankston, Mornington Peninsula and Casey.
- Clubs are ranked by wins, goal difference and goals scored.
- Finals contain 8 or 16 clubs, with each area leader guaranteed a place.
- Knockout rounds continue until a champion is crowned.
- Season progress is automatically saved between fixtures.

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
| Pause | Esc | Esc | Start |

- Hold the shoot button to charge, aim up or down, and release to shoot.
- Hold shoot as a pass arrives to attempt a one-timer.
- Deke to evade a body check. Release turbo to recover stamina.
- F1–F4 cycle available local player slots during a match.
- Enter or the gamepad A button advances applicable replay, intermission or results screens.

Both keyboard layouts can be rebound under **Options → Keyboard bindings**.

### Menu navigation

Use arrow keys, WASD, mouse, or gamepad D-pad. Enter / gamepad A selects; Esc / gamepad B goes back. In the club browser, use left/right for the area, A–Z to jump to club names and Tab / gamepad X to randomize the selection. When starting a season, press R / gamepad Y to start after selecting at least one club.

## Gameplay

- Three skaters and a goalie per team; arcade rules without offside, icing or penalty simulation.
- Three regulation periods, two minutes each by default.
- Tied matches move to one minute of sudden-death overtime and then a shootout if required.
- Wrist shots, charged shots, passing, one-timers, body checks, dekes, saves and puck steals.
- Three unanswered goals activate Fever mode, boosting the streaking team's play.
- Skippable goal replays, period breaks, final results and match statistics for shots, checks and saves.
- CPU opponents with Rookie, Pro and Legend difficulty settings.

### Background music

The web opening credits wait for the imported menu track to load before fading in, with a loading indicator while the game starts. If the soundtrack is unavailable, the game continues rather than getting stuck. The supplied menu track loops continuously across all menus and stops at the beginning of a match. Match music is chosen randomly for each match (avoiding an immediate repeat when multiple tracks exist) and loops until the match ends or the player exits. Match music is currently silent until the remaining tracks are supplied. Music volume is independently adjustable in **Options**. Pausing ducks match music to 15% of its selected level and restores the level on resume. Browsers may require the first tap or keystroke before sound is audible.

## Options and saved progress

| Setting | Available values |
| --- | --- |
| Difficulty | Rookie / Pro / Legend |
| Period duration | 1–5 minutes |
| Season games | 8–22, in increments of 2 |
| Finals clubs | 8 or 16 |
| Reduce shake / flashing | Toggle each independently |
| Sound | On / off (master mute) |
| Menu music | 0–100%, default 55% |
| Match music | 0–100%, default 20% |
| Keyboard bindings | Remappable |

Settings, season state and custom players are saved locally by Godot using `user://bays_arcade_v2.json`. Browser storage is specific to the browser and site origin; clearing site data can remove progress. The test runner uses a separate test save. There is no account synchronization.

## The league — all 53 clubs

The following club names come directly from `data/teams.json`. Club identities and players are fictional.

### Frankston (7)

- Carrum Downs Corsairs
- Frankston Phantoms
- Karingal Kestrels
- Langwarrin Lightning
- Sandhurst Stormtroopers
- Seaford Silver Bullets
- Skye Screamers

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

### Casey (11)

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

The current Arcade Edition gameplay validation completed **5,055 checks with 0 failures**. The headless runner verifies:

- Game data, league scheduling, home/away balance and finals qualification
- Menu flow, player creation, season save/resume and rejection of damaged saves
- Separation of local player inputs, passing, aiming and puck collision boundaries
- Pause, replays, Fever mode, sudden death and shootout logic
- Three completed CPU-versus-CPU matches with bounded puck and save statistics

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

Run from the repository root with Node.js and ImageMagick (`magick`) available. This regenerates the revised arena backgrounds, fans, scrolling strips and skater kits. Other supplied pixel art is already checked in. After renaming teams, run `node tools/refresh-crest-monograms.cjs` to refresh the crest initials while retaining the original shields and colours.

## Project structure

```text
2bay-icehockey/
├── arcade/                Complete runnable browser export
├── art/                   Pixel-art sprites, arenas, crests and bitmap type
├── audio/                 Supplied music tracks
├── data/
│   ├── config.json         League, game and audio defaults
│   ├── music.json          Menu track and randomized match playlist
│   ├── league.json         Area and club organization
│   ├── teams.json          53 club definitions, colors, patterns and names
│   └── players.json        318 player definitions
├── src/
│   ├── autoload/           Game data, audio, pixel renderer, input, season
│   └── scenes/             Menus, match, rink, skaters, puck and tests
├── tools/
│   └── generate-ice-art.cjs
├── project.godot           Godot editor project
├── export_presets.cfg      Portable Web export preset
└── CREDITS.md              Attribution
```

## Credits

**Middle Corral Presents**  
**A Montaigne Kubasek Game**

Original fictional game setting, artwork and game content. The project uses [Godot Engine](https://godotengine.org/), distributed under the MIT licence. See [CREDITS.md](CREDITS.md) for project and engine attribution.

All clubs, players and league identities in the game are fictional; the place names refer to real locations across Melbourne's south east. Branding in the game does not imply official affiliation with a real sports league. No separate game source-code licence has been specified in the repository.
