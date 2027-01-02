# The new simulation core

Rules for working on it: [`CLAUDE.md`](../../CLAUDE.md), "Permanent development principles" and "Permanent requirements for play and AI" (independent actors, player decides, optional internet kept apart from the simulation, 2 GB for everything).

Built beside the playable engine, which is untouched. Code: `game/core/` (1,300 lines), data: `game/core/data/`, tools: `tools/core/`. Read [report.md](report.md) first: what it can and cannot do.

| File | What it is |
|---|---|
| [expectations.md](expectations.md) | what should happen, written before the first run, and every change since |
| [report.md](report.md) | what did happen, failures first |
| [interface.md](interface.md) | how the shell and the AI call it |
| [loops.md](loops.md), [limits.md](limits.md), [assumptions.md](assumptions.md) | every loop with its end, every bound in the code, every judgement |

## How it works, in one page
**One row of numbers for each country.** The row is the country: copying it is a try-out, comparing two rows is an explanation. Old core: one object with side effects everywhere, which made a try-out impossible.

**People** are cohorts of five years, by fifth of income and town or country (220 groups). Nobody changes cohort, so nobody "moves" between ages and a baby boom is still one after fifty years. Years of school and what was learnt stay with the cohort: a cut in schools hits income decades later, for as long as these people work.

**Money** passes between 13 holders: ten kinds of household, firms with their banks, the state, abroad. Every payment has two ends. Output is what machines, roads, schooled people and know-how can make; what is bought moves it around that. No multiplier is written anywhere. What all countries sell is what all buy.

**The state** pays staff, goods, buildings, transfers, and borrows. No debt ceiling is written: lenders work out what a state could at most turn over to them and stop there (Collard, Habib and Rochet 2015). Then bills go unpaid, and at some point it talks with its lenders and part is written off.

**Services** are people first. Money only hires, and only who is trained; training takes years. What the state orders arrives in the measure of its honesty (`reach`), asked every month.

**How people live** (13 conditions, from child deaths to know-how) each follow one equation: the exact sum of what its causes add, the world's trend while it lasts, and what fades of an unexplained distance. So "why" is arithmetic, not a story. Sizes come from studies, and history may move them halfway at most, in proportion to how well it knows (`fit.py`).

**Laws** say what shall be (who, what, how much), not what shall be added. The same law again is the same law. `change` adds.

**Chance** is a function of seed, country, matter and month. New dice elsewhere change no old game.

## Why not as in architecture.md
| There | Here | Reason |
|---|---|---|
| columns for all countries | a row for each | a try-out is a copy of one row; speed is the same in GDScript |
| people age by moving a share on each month | cohorts that stand still | moving shares smears a baby boom over all ages within decades |
| lenders by a table of debt and interest | a rule from what a state can turn over | no number to tune |
| fading of distances set by hand | measured, with its error | the prototype's improvement without cause came from there |

## Tools
```
python3 tools/core/fetch.py       # download 105 series (raw.json.gz is in the repository; only needed for new years)
python3 tools/core/fit.py         # sizes of links from studies and history -> links.json, fitted.json
python3 tools/core/build.py       # the start of 196 countries -> start.json; build.py 2000 for the replay
python3 tools/core/check.py       # everything that must hold; "quick" for one minute
tools/core/run.sh OUTDIR quiet  # the runs behind report.md; steps are listed in the file
godot --headless --path game -s res://core/checks/survey.gd -- out=FILE years=60; python3 tools/core/look.py FILE
godot --headless --path game -s res://core/checks/explain.gd -- tools out=DIR/tools0.json part=0 of=1; python3 tools/core/explain.py DIR tools
```
