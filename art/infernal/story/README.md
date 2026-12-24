# Production story assets

The Infernal Cup script in `data/infernal_story.json` is the second, user-approved production script (24 December 2026). The conversion preserves titles, visuals, dialogue, scene order, next-event cues, the optional Pines exchange and retry lines. Latest requested production changes are applied: the unnamed RINK ATTENDANT, ice resurfacer, generic GOALKEEPER, 55 local clubs and indefinitely locked Alien Abductors. No automatic secret progression is authorized.

The scene mapping uses string keys "1" through "39", then "A1"–"A3". Each has title, visual, next, lines [{speaker,text}], sequence beats (visual text or dialogue index), and an exact res:// image asset path. Scene 3 has an optional array with a club full_name and two dialogue lines. Retry is an array with realm integers 0–3 and one 'any' fallback. Match and progression orchestration belongs to the actual campaign manager, not this JSON or art branch.

All 42 images are distinct original pixel-art compositions at 480×270, authored at a 240×135 grid and integer-enlarged. They incorporate existing faction assets, realm-specific architecture, atmospheric terrain, objects and event-specific staging. They depict story locations only; no new playable rinks beyond the four shared realms and locked Orbital Arena. They do not contain rendered dialogue, leaving the game renderer responsible for text and player/club substitutions.

Regenerate and review from repository root:
```sh
python3 tools/generate-infernal-story-art.py
python3 tools/check-infernal-story.py
python3 tools/preview-infernal-story-art.py /tmp/infernal-story-preview
```
Requires Python 3, Pillow and DejaVu Sans for the review sheets. The locked secret's data and art may be included but must remain unreachable in runtime until separate explicit approval of conditions.
