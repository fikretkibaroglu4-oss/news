# For the simulation session: start here

Wait for the owner's approval. Then read, in this order: `CLAUDE.md`, [architecture.md](architecture.md), [roadmap.md](roadmap.md) (your column), and only when needed [findings.md](findings.md). Work on your own new branch from `claude/funny-darwin-ttd27g`. Do not merge `claude/simulation-audit-backup`; its probes are worth porting, its patches are not.

**First**: stage 0 with the AI session, then S1.
1. Write `contract/` schemas and recorded examples from `research/law/law.py` (`LAWS`).
2. Build `game/core/` from nothing beside `game/sim/`. `research/core/core.gd` shows the equation, the money book and the choice by matter; **read it, do not copy it**: sizes are not calibrated, debt drifts down, `LOSE` and `taste` are stand-ins for §6.
3. Port the probes first, see them fail, then build.

**Traps already found** (each cost time here)
- An instrument that writes a condition directly wins over honest ones.
- Capacity must be asked every month, not stored at the start.
- Trade links let one collapsing country take all others to infinity unless lenders stop lending and spending is cut.
- A free law without losers becomes everyone's choice. Short forecasts kill schools.
- Base unknown → range and *unknown*. A constant share of GDP is the old fault in new clothes.
- Weak states gain less from good institutions. Do not "fix" that.
- Without catching up and slow luck, countries move up to 50 times too alike. Add `v3` to a command to switch them on in the prototype. Keep `replay` and `replay_fit.py` running from the first day.
- Codes of the World Bank governance series are now `GOV_WGI_PV.SC`, `_CC.SC`, `_VA.SC`.

**Commands**: `godot --headless --path research/core -s probe.gd -- MODE` (solve, match_need, repeat, neglect, others, actors, rest, agenda, replay, loops, bench); `python research/law/law.py people.json vparty.RData` in `research/law` (needs `pyreadr`; the file is `data/vparty.RData` of the R package `vdeminstitute/vparty`, not kept here because of its licence).
