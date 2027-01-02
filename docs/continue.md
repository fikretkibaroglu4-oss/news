# Continue here

> **Out of date since 2 January 2027.** The owner approved a new simulation core. Start with [review/continue-simulation.md](review/continue-simulation.md) or [review/continue-ai.md](review/continue-ai.md). "What the owner wants" below still holds.

For a fresh session working on the overhaul outside the AI. Short on purpose; evidence is in [simulation-audit.md](simulation-audit.md), the plan in [alpha-1.1-plan.md](alpha-1.1-plan.md), stage by stage in [alpha-1.1-progress.md](alpha-1.1-progress.md).

## Permanent development principles
Set by the owner on 2 January 2027. They hold for every session and every part of the project.

- **Find problems yourself.** Take responsibility for discovering them; do not rely on the owner to question the work.
- **Before significant implementation:** challenge your assumptions, look into alternatives, and establish what evidence would show that your approach is wrong.
- **After implementation:** actively try to disprove your own conclusions. Look at edge cases, unintended consequences, hidden assumptions, artificial constraints and interactions with other systems.
- **Check the tests.** Verify that they measure what they claim. Where appropriate, introduce controlled failures in isolated copies to confirm that the tests detect them.
- **Independent review** before a substantial milestone is called complete: use a reviewer subagent where available. Give it the original requirements and the implementation without steering it towards your conclusions. It critically investigates correctness, architecture, realism, gameplay and quality of verification.
- **Settle what it finds.** Investigate and resolve legitimate findings independently, repeat verification after significant corrections, and document honestly whatever stays unresolved.
- **Implementation, correctness, realism and actual gameplay quality are four different things.** Never assume that one proves the others.
- **Use your own judgement throughout.** Do not wait for the owner to name obvious next steps or to question questionable decisions.
- **In proportion.** Apply this according to the significance of the work: no needless bureaucracy, excessive narration or wasted context.

Every continuation document written from now on carries this section and the next, so that a session that reads only that document has them too.

## Permanent requirements for play and AI
Set by the owner on 2 January 2027, evening. They hold for every session.

**Independent political actors, no yes-men.** Ministers, advisers, opposition leaders, foreign governments and other political actors can challenge the player's decisions, name flaws, explain risks, disagree and propose alternatives, out of their knowledge, interests, ideology, responsibilities and circumstances. The same holds for diplomacy, military decisions, economic policy and every other political interaction.
- Advice is not authority. An economically disastrous but legally possible law can be explained as a terrible idea, exactly and with reasons, and the player may still submit it to parliament, seek support for it and face the consequences. Player agency is preserved.
- Do not manufacture disagreement. Do not artificially weaken political actors either.

**Optional internet access**, part of the AI architecture, for unfamiliar concepts, economic activities, legislation, historical precedents, official statistics and other information that genuinely improves understanding and play.
- Reliable primary sources first; verify; give sources and dates where relevant; protect the player's privacy.
- Real-world information and the evolving simulation stay distinct. Never silently overwrite simulated history, never introduce future knowledge.
- The game stays fully playable offline without losing its fundamental abilities.

**Memory: 2 GB for the whole game including AI** (replaces 1.6 GB). More memory is allowed, not a thing to be used up. Models and designs excluded under the old limit are to be assessed again.

## Now

**The investigation is complete.** The owner closed it on 1 January 2027 and moves to a fresh session. The proposed design and the trial slice are **not approved**. Change nothing in the game until the owner says so there. Then: step by step, re-measure, report real results.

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
| Stage 1 repairs and reworked reasoning (version C) | only as `tools/audit/stage1-uncommitted.patch`, on top of `d18a350`. **Unapproved**, test suites not run on all of it |
| Stage 2, half built (voter groups, real people) | only as `tools/audit/stage2-half-built.patch`, on top of `d18a350`. **Unapproved**, had a parse error |
| Stages 4, 5, 6 | open |

Leave both patches as they are. A fresh checkout holds the game as of stage 1, without them.

Backup of everything needed to repeat the measurements: branch `claude/simulation-audit-backup` (never merge it), start at `tools/audit/README.md`. The documents are edited here and copied there.

## Investigated

All simulation systems, versions A, B and C: findings F1 to F18, proposed design, order of work and tests are in the audit. The owner has not yet said what they think of the design.

Real-world data: never treat links between countries as causes. Grades A to D and the rule are in F17.

## Not done

- Literature search for causal sizes (grade A).
- Seats and parties against real votes; rates of wars and sanctions against real ones.
- Most runs use one or two seeds.

## Coordination with the AI session

Its handover is `docs/continue-ai.md`, its findings and its own proposed architecture `docs/custom-laws-audit.md`, both on its branch (read at `13728e7`; not approved by the owner either). Its branch holds our stage 0 and 1, not the patches. It asked four questions on 1 January 2027. We answered the same day, and its proposal now builds on our chain: a player’s law is an instrument like any other (kind, condition, amount, people reached), uses our bills and votes, joins a running instrument on the same matter, and has no effect numbers of its own.

| Its question | Our answer, all of it only if the owner approves |
|---|---|
| Does `passing(dispute)` stay one number? | No: votes party by party. A start is in the stage 2 patch (`SimParliament.favour`, `chance`, `count`; `stand` = [market, order]). It then drops its own `chance()`; `passing` stays as a wrapper |
| Is `SimBudget.ledger` the one place for taxes and spending? | It should be, but today it only displays: three income rows, seven spending rows, partly estimated, player’s country only. Tax bases, rates and limits of cuts are missing and belong in the budget module, once |
| Will effects be sized by money and people reached? | Yes: decision → condition → figures. Repeated laws do not stack. The form of effects changes and is agreed with it before building. `estimate`, `apply`, `survey` keep their names; `diminish` goes |
| Shared data on people and branches? | Yes, one read-only table, source and year per value, unknown stays unknown. The stage 2 patch has eight voter groups, no branches |

Agreed: no second economy, no second parliament; four separate results (possible, affordable over time, liked, passes); custom laws give the engine the same inputs as prepared decisions.

Settled between the sessions, subject to the owner: tax bases go into the budget module once. Unknown stays unknown in the shared table; where a law needs a missing value, a range is worked out when asked, marked as an estimate, never written back. Columns of the table: section 4 of its audit.

Order it proposes: owner decides on both documents → shared table → our trial slice → player-written laws on those three subjects → the rest.

Still open:
- Who builds the shared table, and who owns the population that moves during play: its `sim/accounts.gd` or our conditions for all 196 countries. One of them, not both. The owner decides.
- Point 1 of its section 4 still speaks of "estimated" and "assumed" values in the accounts, against the rule above. To be cleared up.
- Parties have no positions in the data. The stage 2 patch has a first attempt (`creed`, `party_facts`), unproven.

Both sessions are handed over to fresh ones. Neither builds before the owner has decided.

## Next, after approval only

1. The owner reviews both audits together and decides on one shared design.
2. Step 1 of "Order of work" in the audit: the trial slice, then stop and show results.
