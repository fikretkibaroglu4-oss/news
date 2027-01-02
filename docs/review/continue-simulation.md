# Simulation session: start here

> **S1 is done** ([../core/report.md](../core/report.md)) and was approved by the owner on 2 January 2027. The second milestone is under way on `claude/simulation-core`: debt and its failures, prices, money, banks, know-how, other governments, unfamiliar laws. Start with [../core/README.md](../core/README.md), [../core/validation.md](../core/validation.md) (data nobody may look at) and `docs/core/s2.md`. What follows is the older text for S1; its rules about the AI, the traps and the owner's wishes still hold.

**Approved by the owner on 2 January 2027:** rebuild the simulation core, keep the shell, end compatibility with Alpha 1.0 saves. Start with S1. **Not approved:** any AI approach, any training, a release, a pull request, asking V-Dem for the licence.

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

## Before writing code

```bash
git fetch origin claude/architecture-review claude/serene-bardeen-mcsj7w
```
Start your branch from `origin/claude/architecture-review`: its `game/` is that of `claude/funny-darwin-ttd27g` unchanged, plus these documents and prototypes. Merge no other branch; `claude/simulation-audit-backup` has probes worth reading and patches that are not to be used.

Read, in this order:
1. The owner's rules: `git show origin/claude/serene-bardeen-mcsj7w:CLAUDE.md` (not on this branch), and "What the owner wants" in [../continue.md](../continue.md). Its "Now" and "Rules in force" are out of date.
2. [s1-acceptance.md](s1-acceptance.md): what S1 has to show.
3. [architecture.md](architecture.md) §1–5, 9, 11, 12. It is a proposal, not a law: change what proves wrong and say so.
4. [open.md](open.md): what my prototype does **not** show. [findings.md](findings.md) when needed.

## S1: what to build

In `game/core/`, beside `game/sim/`, connected to nothing:

| Part | Scope in S1 |
|---|---|
| `tables`, `state` | data with source and grade, state by columns, save and load, copy of one country, one random stream per country, system and month |
| `people` | cells by age, income, place: births, ageing, deaths, income |
| `accounts` | double entry: taxes, transfers, spending on health, schools, safety, debt, lenders |
| `conditions` | the equation over services and circumstances |
| `instruments` | *give, tax, provide, forbid*: start, carry out, **expand, cut, change**, end |
| `why` | shares of causes, run without one decision |

Not in S1: opinion, parties, elections, governments, trade, war, pages, AI. The old engine keeps running the game and is not deleted.

**Order**: write the expectations and bars of s1-acceptance and commit them → write the checks, see them fail → build → report. Read `research/core/core.gd`, do not copy it: it has written limits, no double entry and uncalibrated sizes.

**At the end of S1**: report all checks to the owner, failures first, and **stop**. S2 needs a new yes. S1 cannot show whether the game is realistic or feels like governing; do not claim it.

## The door for AI stays open

How a player's words become an instrument is being investigated by the other session. So:
1. The core takes **instruments**, never words, readings or model output. In S1 they are written by hand in tests. Build no `reading` format, no fake reader, no form.
2. An instrument is a list of acts with *named* arguments. Acts stand in a table with the arguments they know, so new acts and arguments can be added without touching callers.
3. An argument the core does not know comes back by name. Never dropped, never guessed.
4. Trying out is free of side effects, cheap and repeatable, also for incomplete instruments and for several variants side by side, so that an AI could propose, look and revise.
5. What the player can see can be asked for as data. Ministers, parties and states act through the same commands as the player, so that any of them could later be led by another mind.
6. Player's text, origin and version are kept with the instrument but never read by the core. Commands are recorded, so a saved game never needs a model to be repeated.

Needs of the AI session arrive in `docs/ai-needs.md` on its branch. Read them when S1 is done, not before every step.

## Traps already found
- An instrument that writes a condition directly beats all honest ones.
- Capacity has to be asked every month, not stored at the start.
- Debt without lenders who stop lending runs to infinity, and trade carries one collapse to everybody. Find the real cause that ends it, do not write a limit.
- A free law without losers becomes everyone's choice. Short forecasts kill schools.
- Base unknown: range and *unknown*, not a constant share of GDP.
- Weak states gain less from good institutions. Not a fault.
- Without catching up and slow luck, countries move up to 50 times too alike (`v3` switches them on in the prototype).
- World Bank governance series are now `GOV_WGI_PV.SC`, `_CC.SC`, `_VA.SC`.

## Commands

[Godot 4.8](https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip). `python3 tools/check.py` runs the game's own tests (needs `GODOT=path/to/godot`). Starting state, run on this branch on 2 January 2027: 85 tests, 109,235 checks, all passed, 143 s. That says the old game is intact, not that it is good.
The prototype has to be imported once after a fresh clone, otherwise it stops with "Core not declared":
```bash
godot --headless --path research/core --import
```
```bash
godot --headless --path research/core -s probe.gd -- solve v3
```
Other modes: match_need, repeat, neglect, others, actors, foresight, rest, agenda, replay, loops, bench. Without `v3`: the first version.
