# Progress

Resume here.

- Done: map pipeline and Apple Maps style, simulation, content (64 events, 32 policies, 12 actions), saves, UI, real data for 196 countries, neutral wording.
- In progress: Wikidata download (alliances, missing leaders, terms of office), then `python3 -I tools/data/build.py`.
- Next: stage checks by a fresh subagent (30 random values against the sources), then polish and builds for three platforms.
- Not verified: exported builds on Windows and macOS, screen readers on a real desktop.

Commands: `tools/test.sh` runs every test; `tools/shots.sh OUT` takes screenshots;
`godot --headless --path game -s res://tests/balance.gd -- FRA KEN` plays countries for tuning.
