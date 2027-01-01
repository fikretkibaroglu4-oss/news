# Continue here

For a fresh session working on the overhaul outside the AI. Short on purpose; evidence is in [simulation-audit.md](simulation-audit.md), the plan in [alpha-1.1-plan.md](alpha-1.1-plan.md), stage by stage in [alpha-1.1-progress.md](alpha-1.1-progress.md).

## Now

**Investigation only. Do not change the game** until the owner has reviewed the audit and the proposed design. Then: implement step by step, re-measure, report real results.

## What the owner wants

- Realistic, coherent, worth playing. Quality over quantity; passing tests is no evidence of quality.
- Fix causes. No arbitrary caps, waiting times, multipliers, deliberate incompetence or balancing devices that hide a fault. Historical data informs, it does not restrict.
- Do not tune toward a result ("competent play must win"). If something surprises, find out why before changing it.
- Ministers, opponents and foreign governments are intelligent, and differ by interests, beliefs, duties, institutions, aims and circumstances.
- No new variable or complexity where an existing system can carry the meaning. Mind speed, upkeep and all 196 countries: one shared design, no technical debt.
- **Be brutally honest about quality, your own work first.** No softened wording, no inflated ratings. Judge the game by how well it does what it is for: governing a real country, understanding its problems, living with the consequences. Holds for every review and report from now on.
- Explain significant design decisions. Keep the original behaviour and unreviewed changes apart.

## Rules in force

- Branch `claude/funny-darwin-ttd27g` only. No release of Alpha 1.1, no pull request unless asked. Another session owns the AI on `claude/serene-bardeen-mcsj7w`: build to its `docs/ai-interface.md`, do not touch `app/mind.gd`, `reader.gd`, `draft.gd`, `advisor.gd`, `answers.gd`, `sources.gd`, or the plan.
- Real people: real names, offices, parties with source and date; never invented quotes, crimes, illness or death.
- House style: compact GDScript with tabs, sober English. `python3 tools/check.py` runs everything.

## State of the work

| What | Where |
|---|---|
| Stages 0 and 1 | committed (`166d027`, `d18a350`) |
| Stage 1 repairs and reworked reasoning (version C) | uncommitted; backup `tools/audit/stage1-uncommitted.patch` on top of `d18a350`. Not reviewed, test suites not run on all of it |
| Stage 2, half built (voter groups, real people) | git stash; backup `tools/audit/stage2-half-built.patch` |
| Stages 4, 5, 6 | open |

Backup of everything needed to repeat the measurements: branch `claude/simulation-audit-backup` (never merge it), start at `tools/audit/README.md`. The documents are edited here and copied there.

## Investigated

Economy, budget, circumstances, needs, impact, all decisions against their problems, repeats, limits, advice, events, neglect, population, diplomacy payments, arms, foreign policy choices: F1 to F15.

## Still open

1. After a war: the economy falls for ten more years in two test games (−53% and −75%); find out why.
2. Opponent, parties, elections, voters: what they look at.
3. The other 195 countries: which conditions change at all.
4. Map of how systems feed each other; speed (now about 44 ms a month); proposed design, tradeoffs, checks.
5. Report to the owner, then wait.
