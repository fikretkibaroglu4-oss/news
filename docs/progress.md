# Progress

Resume here.

- Done: globe map, 83 events, 32 reforms, 18 standing policies with sourced starting figures, 12 diplomatic actions, saves (version 2), flags, real figures for 196 countries, leaders, elections, relations from UN votes, alliances and 2025 conflicts.
- Checked: stages 2 and 3, findings and fixes in `checks/`.
- Next: final builds and the stage 4 check.
- Not verified: exported builds on Windows and macOS, screen readers on a real desktop.
- Known gaps: `wikidata_votes` was never downloaded (rate limits); presidential dates come from the World Factbook instead. Tariffs are the 2022 World Bank averages, older than the 2025 changes.

Commands: `tools/test.sh` runs every test; `tools/shots.sh OUT` takes screenshots; `tools/bench.sh` prints timings;
`godot --headless --path game -s res://tests/balance.gd -- FRA KEN` plays countries for tuning.
