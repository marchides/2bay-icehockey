# Infernal Cup visual asset proposal

This isolated art pass adds 16 opponent identities and the secret Alien Abductors. It does not implement story mode, unlocks, match logic, exhibition availability, or AI attributes. The existing 55 regional clubs, regular arenas, roster data, audio, normal modes and saves are unchanged.

**Order and identity:** `data/infernal_campaign_art.json` is the proposed campaign-only art manifest. It includes the approved names, 16 fixed-order slots, four shared group arenas, distinct colours/faction silhouettes, and a secret team with a separate orbital rink. Keys are stable; numeric IDs are art row indices, not the regular game IDs.

## Runtime compatibility
- `kits.png`: 640 × 1088 RGBA, 20 × 32-pixel pose columns, 34 rows. For a fantasy team ID `i`, home row `2*i`, away row `2*i+1`; skate contact point remains (16, 27). Poses follow the existing frame order including charge, shot, check, fall, goalie and direction/stride transitions. Directional flip follows the current rink renderer convention. Framing is per-cell clipped to avoid neighbouring teams' pixels.
- `crests.png`: 256 × 96, 8 columns of 32px cells, containing 17 crests. Use `(i % 8, floor(i / 8))`.
- `arena0.png` through `arena4.png`: 672 × 270, existing rink geometry, goal/faceoff paint and 480px camera crop. The five art backgrounds contain a faint realm centre emblem, not a changed collision boundary.
- `fans.png`: 672 × 480, four animated 24px bands per realm. Existing crowd convention: `realm*96 + frame*24`; top band at y=19 and lower 4 rows at y=250.
- `strips.png`: 700 × 110, two 11px board strips per realm, each seamless in 100px periods; realm's two row offsets are `realm*22` and `realm*22+11`. Boards retain current scrolling geometry but use campaign text, separate from regular signage.

When implementing story mode, keep these atlases separate from the local `Pixel.images.kits/crests/fans/strips`; use a campaign-only opponent descriptor and explicit asset namespace. Do not append entries to the regular 55-club catalog or change the regular save. Preserve the existing 672 × 270 world/480 × 270 camera. Use the palette contrast override logic for home and away, plus special goalie gear. Future gameplay tests must exercise rendering, camera, puck/marker readability, animation and finish/retry/resume through a real campaign match. No real match was played with these assets in this art-only branch.

## Reproducible generation and review
From repository root, run:
```sh
node tools/generate-infernal-art.cjs
python3 tools/check-infernal-art.py
python3 tools/preview-infernal-art.py /tmp/infernal-preview
```
Requires Node.js, ImageMagick, Python 3, Pillow and DejaVu fonts. The previews show sheets of team crests, home and away skaters, goalie and all five complete rinks. Rink images include a deterministic 5-on-5 art fixture, not simulation screenshots. Nearest-neighbour upscaling preserves true pixel edges. This generator only writes `art/infernal/`, unlike the regular generator.

Visual QA should still be repeated after the final normal-graphics pass and actual campaign integration. Production play and publication are separate decisions.
