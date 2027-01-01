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

All simulation systems, versions A, B and C: findings F1 to F18, proposed design, order of work and tests are in the audit. **Waiting for the owner’s review.**

Real-world data: never treat links between countries as causes. Grades A to D and the rule are in F17.

## Not done

- Literature search for causal sizes (grade A).
- Seats and parties against real votes; rates of wars and sanctions against real ones.
- Most runs use one or two seeds.
- Agree the new form of effects with the AI session before step 1. Talked once (1 January 2027): it wants custom laws to feed the same inputs as prepared decisions, no second economy or parliament, and four separate results (feasible, sustainable, popular, passes). It needs: votes party by party, tax bases and limits of cuts in `SimBudget` (the ledger only displays today), sizing by money and people reached, one shared read-only table of population groups and branches. Its findings: `docs/custom-laws-audit.md` on its branch. Who builds the table is for the owner to decide.

## Next, after approval only

Step 1 of "Order of work": the trial slice, then stop and show results.
