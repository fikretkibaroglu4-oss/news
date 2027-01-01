# Reproducing the audit

This branch (`claude/simulation-audit-backup`) is a **backup**: documents, measurements and two patches. It is not meant to be merged. Start with [docs/continue.md](../../docs/continue.md), then [docs/simulation-audit.md](../../docs/simulation-audit.md).

**The patches are unreviewed proposals. They are not part of the game and were not accepted by the owner.**

| File | What | Base |
|---|---|---|
| `stage1-uncommitted.patch` | version C: economy repairs, lending, caps changed and removed, repeats renewed, ministers and foreign governments reworked, `tests/study.gd`, `tests/extremes.gd`, `tools/study.py`, `tools/real_terms.json` | `d18a350` |
| `stage2-half-built.patch` | voter groups, real people, politics page. Had a parse error when put aside | `d18a350`; overlaps with the other one in economy, effects, levers, own, politics, council, sim, panels |

## Run it

Needs Godot 4.8 (`godot` on the PATH or in `GODOT`) and Python 3.

```bash
tools/audit/run.sh setup
```
```bash
tools/audit/run.sh B solve NGA
```

`setup` builds clean copies in `/tmp/audit`: A (`9f88884`, before the overhaul), B (`d18a350`, committed stage 1), C (B with the patch). All runs are seeded: the same version gives the same numbers.

| Mode | Arguments | Question | Time |
|---|---|---|---|
| `solve` | countries | Does solving every living problem change any figure? | 1 min |
| `cure` | part 0 to 3 | How far can ten years of every answer push each problem? | 1 min a part |
| `match` | 0 or 1 | Is a decision worth more where its problem is worse? | seconds |
| `cover` | 0 to 3 | In how many countries is a problem known, absent, unknown? | seconds |
| `repeat` | country | One decision once against at every chance: peak and what is left | 10 min |
| `caps` | countries | How often do the limits bite, how much do they hide? | 1 min a country |
| `answers` | none | Same trouble in 195 countries: how many different answers? | seconds |
| `advice` | none | Same cabinet, ten countries: how often the same advice? | seconds |
| `world` | none | Repeated visits and aid; worth of a trade deal; arms | 3 min |
| `war` | country, attacker, attacker | Ten years after a war, against the same world without it | 2 min |
| `people` | none | Births, migration and population over 20 years | 3 min |
| `neglect` | none | 20 years of nothing, and of cutting health, schools, building | 3 min |
| `rival` | none | What the opponent campaigns on, by style | 5 min |
| `others` | none | Change in the other 195 countries in ten years | 1 min |
| `after` | country, attacker | Why an economy keeps falling after a war | 1 min |
| `bench` | none | Milliseconds a month | 1 min |

`probe4.gd` asks what moves the other countries: `moved SEED` and `touch 0..3` (1 min each). It needs a copy with `python3 scripts/instrument.py GAME_DIR` applied, never the real game: `godot --headless --path GAME_DIR -s res://tests/probe4.gd -- moved 4`. `scripts/ties.gd` counts changed relations.

Real data: `python3 scripts/within_countries.py GAME_DIR/data/circumstances.json` (World Bank API, numpy) and `scripts/conditions_explain.py GAME_DIR`. Associations, not causes; see F17.

Governing styles over ten years (`results/study*.txt`) come from `tools/study.py` in the stage 1 patch: `python3 tools/study.py OUT.json --game /tmp/audit/C/game --years 10 --seeds 2`. study1 = B, study2 = an earlier state of C, study3 = later C, two styles only.

`scripts/` holds small helpers that assume paths of the old machine; adapt before use. `foreign_wars.gd` and `untouched_decade.gd` go into `game/tests/` like the probes. `wikidata_people.py` is the start of the real-people fetch; Wikidata answers 429 and asks for pauses of about 1000 seconds.

`results/` holds the raw output behind the audit, one file per mode, version and part. Prefix `vA`, `vB`, `vC` = version. `wars_*` are from `foreign_wars.gd`; those named B come from an earlier state of C whose foreign policy was still that of B. `o*.txt`: where order came from in C before caps were removed.
