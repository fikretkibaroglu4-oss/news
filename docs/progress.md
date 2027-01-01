# Progress

Resume here.

- Done: map pipeline, simulation core, content (43 events, 32 policies, 12 actions), saves, UI shell, tests on synthetic fixtures.
- Next: `tools/data` pipeline -> `game/data/countries.json` + `world.json` (needs World Bank, IMF, UN, Wikidata hosts).
- Then: stage 2 check (playable slice), all 196, polish and builds.

Commands (from `game/`): `godot --headless --path . -s res://tests/run.gd` runs the tests;
`xvfb-run godot --path . -s res://tests/shots.gd -- OUT fixture` takes screenshots.
