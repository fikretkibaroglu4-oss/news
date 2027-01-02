# Roadmap, contracts, risks

**Owner, 2 January 2027:** the new core is approved, S1 begins. Everything marked AI is **suspended**: the AI session investigates alternatives first ([continue-ai.md](continue-ai.md)). Each later stage needs its own yes. **No number in this table is approved**; see the last part of [s1-acceptance.md](s1-acceptance.md). Each stage ends with a build that runs and with its checks green; a stage that fails its checks is not "nearly done". No dates: how long a stage takes is not known.

## Order

```
0 contract ─┬─ S1 core slice ── S2 whole country ── S3 governments ── S4 world, war ── S5 situations, content ─┐
            │        └────────────── UI1 matters, laws ─── UI2 money, people, politics ──── UI3 world ─────────┼─ 6 join, tune, weak PCs ─ 7 locked test ─ owner
            └─ AI investigation ── owner decides ── (A1–A4 or something else) ─────────────────────────────────┘
```

| Stage | Who | Build | Done when |
|---|---|---|---|
| **0 Contract** | both | **Postponed.** For S1 only the rules under "The door for AI" in [continue-simulation.md](continue-simulation.md); no `reading` format, no fakes | After the AI investigation and the owner's decision |
| **S1 Core slice** | simulation | `state`, `tables`, `conditions`, `accounts` (health, schools, safety, transfers, taxes, debt), `people`, `instruments` with *give, tax, provide, forbid*, `why` | [s1-acceptance.md](s1-acceptance.md): logic and books hold, behaviour is explained, realism is reported. Then stop and report |
| **S2 Whole country** | simulation | all acts and conditions, prices, jobs, trade, opinion, parties, votes, elections, states without elections | Ten real programmes within a factor of two of their real cost; ten-year changes as spread as in real life (within 1.5×); start election returns today's seats in every parliament with data; opinion explained by causes; replay 2000–2018 on held-out countries explains clearly more than the catch-up rule alone (13%; the prototype reaches 10% alone, 17% together) |
| **S3 Governments** | simulation | matter, options, composed options, forecast, ministers | Same trouble, 195 governments: no answer above 30%; no instrument above 20% of all choices; advice differs between ten unlike countries; the spread between countries after ten years is within 1.5× of the real one |
| **S4 World** | simulation | interests, offers, treaties, organisations, forces, war | A visit repeated with nothing new to offer changes nothing; a deal both sides clearly gain from is found if it exists, and nobody signs against own interest (port of `research/talks`); cutting a budget does not remove an army next month; average war in the range of the published study |
| **S5 Situations** | simulation | hazards, stages, texts taken over from events | No situation changes opinion or money except through the state; each can be ended by more than one way; none starts where its cause is absent |
| *A1 Form (suspended)* | AI | law page with slots, lists from `view.ontology`, questions only from the engine, no model needed | All 30 recorded laws can be entered by hand; a wrong reading is mended by one click per slot |
| *A2 Reader (suspended)* | AI | model proposes the slots; see [ai.md](ai.md) | Bars of `research/ai/CRITERIA.md` on new unseen messages. Not reached → the page says "please check", never acts by itself |
| *A3 Talks (suspended)* | AI | terms and argument read from the player's answer, engine values them | No offered term lost without a word (200 unseen answers); same |
| *A4 Voice (suspended)* | AI | Sentences with gaps for ministers, parties, states, filled from `view.facts`, by character, mood and history | No sentence twice within a game year; every claim comes from a fact; 200 samples read by hand. A model only if one passes the voice part of `research/ai` without a single wrong claim |
| **UI1–3** | whoever owns the stage | Pages of [architecture.md](architecture.md) §13 on `view` only | No `sim.s[` in `app/` or `ui/`; screenshots looked at; 60 pictures a second while a month runs |
| **6 Join** | both | old `sim/` deleted, packaging with model, tuning | 2 GB peak (1.6 until 2 January 2027) for the whole game on Windows, macOS, Linux with 4 GB RAM and no graphics card; month ≤ 0.5 s felt; 20 whole games of 20 years without a dead end |
| **7 Locked test** | AI | `ideas.txt`, once | as in `CLAUDE.md` |

The old engine stays in the game until S2 and UI1–2 are done; then the switch is made in one step. The two never feed one game together.
**First decision point after S1**: the owner gets the full report, failures first, and decides about S2. S1 has no pages, so it cannot show whether it *feels* like governing; that can be judged only with UI1. And S1 does not show that the world is realistic; S2 does.

## What each session owns

The AI column and the shared contract are proposals, suspended with the AI approach. For now: simulation session `game/core/` and its checks; AI session `research/` and documents only.

| | Simulation session | AI session |
|---|---|---|
| Files | `game/core/`, `tools/data`, `game/data`, probes, pages for matters, money, people, politics, world | `app/mind.gd`, reader, law page and talks page, `tools/mind`, `research/ai`, packaging of model and server |
| Promises | `view.*` and `command.*` never change meaning without a new version; every refusal has a reason as a fact; a term that it does not know is returned in `unread`, never dropped | delivers only `reading`; adds no number the player did not write; game is complete with AI off; no call blocks the picture or the month |
| May not | read model output, know prompts, parse text | touch state, decide sizes, direction or consent, put claims in texts that are not in `facts` |
| Shared | `contract/` (change = both agree, recorded examples first), `text.gd`, memory budget: game 500 MB, AI 1,000 MB, reserve 100 MB | |

**When they disagree** about a law (once there is a contract): the recorded example decides, not either side's tests.

## Risks

| Risk | How likely, how bad | What to do | Instead |
|---|---|---|---|
| No small model reads laws well enough | **Seen** in a preliminary study, see [ai.md](ai.md) | Open: AI investigation | Larger model for PCs that have more memory, as an option; the limit of 1.6 GB stays for the default |
| Sizes of links are mostly judgement | **Seen**: links alone explain 4% of what really differed between countries, 10% with catching up | Fit inside countries over time, catching up, luck, ranges; grades shown | Fewer, broader links |
| Full core too slow on weak PCs | Possible | Measure at the end of S1 on the real thing | Fewer reviews a month; C++ for 300 lines |
| Governments still feel alike | Possible | S3 checks; interests from data | Hand-written doctrines for kinds of states, never for single countries |
| Rich simulation nobody sees | Likely if UI is last | UI1 runs beside S2; matters first | – |
| V-Party licence | Open: the [codebook](https://www.v-dem.net/documents/6/vparty_codebook_v2.pdf) says all rights reserved, the [main dataset](https://v-dem.net/data/the-v-dem-dataset/) is CC BY-SA | Ask V-Dem before shipping | Ideology tags from Wikidata (CC0), rest unknown |
| LFM licence ends at $10M yearly revenue | Only if chosen | Owner decides | Models under Apache 2.0 |
| 2,000 lines of content to rewrite | Certain | Composed laws replace most prepared ones; texts only where they carry a story | – |
| Real parties and states in fiction | Possible offence | Positions from published data with source, same rules for all | – |

## Alternatives looked at and dropped

- **Agents for single people**: 196 countries × thousands costs too much memory and explains nothing better than 50 cells.
- **A model that simulates the world itself** (asks AI what happens): not repeatable, invents figures, and the models tested here cannot even tell the direction of an effect reliably.
- **A published macro model** (input-output tables, general equilibrium) for each country: data for about 70 countries, no politics, hard to explain to a player.
- **Simulating only neighbours in detail**: would make two kinds of countries; not needed for speed.
- **Keeping points and hiding them**: the same fault with better manners.
