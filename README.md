# 2 Bays Ice Hockey League — Arcade Edition

Original retro arcade ice hockey in a fictional league set in south east Melbourne, between Port Phillip Bay and Western Port. Features 53 fictional clubs, 318 players, exhibition games, season and cup modes, local multiplayer, and custom players.

## Play the current web build

The complete browser export matches the latest hosted arcade build, including the Middle Corral / Montaigne Kubasek opening credits, revised rink and crowds, scrolling rink-side branding, pixel-art uniforms and mobile controls.

Serve from the repository root:

```sh
python3 -m http.server 3939
```

Open http://localhost:3939/arcade/ in a WebGL 2-capable browser. (Do not open the HTML directly from disk.)

## Develop and test

Install Godot 4.4.1 and its matching export templates separately. Open project.godot in Godot, or run the following commands from the repository root:

```sh
godot --headless --path . --import
godot --headless --path . res://src/scenes/test_runner.tscn
godot --path .
```

The editor project contains the gameplay, menus, league data, art and headless tests. The arcade/ directory contains the checked-in, playable web export, including its custom opening HTML. A standard Web export can be generated into build/web/; it does not automatically include the custom opening HTML.

The revised rink, fans, scrolling strips and skater kit graphics can be regenerated with Node.js and ImageMagick by running node tools/generate-ice-art.cjs from the root. Other supplied art is checked in.

See CREDITS.md for attribution.
