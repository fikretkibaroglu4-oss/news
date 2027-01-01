# Progress

Resume here.

- Done: map, simulation, 83 events, 32 policies, 12 actions, saves, UI, real figures for 196 countries, engine and screens refactored (see `architecture.md`), first independent check and its fixes.
- In progress: Wikidata download (alliances, missing leaders, terms of office), then `python3 -I tools/data/build.py`.
- Next: rebuild with leaders and alliances, second independent check, final builds for three platforms.
- Not verified: exported builds on Windows and macOS, screen readers on a real desktop.

Commands: `tools/test.sh` runs every test; `tools/shots.sh OUT` takes screenshots;
`godot --headless --path game -s res://tests/balance.gd -- FRA KEN` plays countries for tuning.
