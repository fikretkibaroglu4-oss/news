# Roadmap, contracts, risks

Nothing starts before the owner approves. Each stage ends with a build that runs and with its checks green; a stage that fails its checks is not "nearly done". No dates: how long a stage takes is not known.

## Order

```
0 contract ─┬─ S1 core slice ── S2 whole country ── S3 governments ── S4 world, war ── S5 situations, content ─┐
            │        └────────────── UI1 matters, laws ─── UI2 money, people, politics ──── UI3 world ─────────┼─ 6 join, tune, weak PCs ─ 7 locked test ─ owner
            └─ A1 form without model ── A2 reader ── A3 talks ── A4 voice ─────────────────────────────────────┘
```

| Stage | Who | Build | Done when |
|---|---|---|---|
| **0 Contract** | both | `contract/`: schemas of `reading`, `draft`, `offer`, `facts`, `matters`; 30 recorded examples each; a fake core and a fake reader | Both sides run against the fakes |
| **S1 Core slice** | simulation | `state`, `tables`, `conditions`, `accounts` (health, schools, safety, transfers, taxes, debt), `people`, `instruments` with *give, tax, provide, forbid*, `why` | Port of the probes: *repeat* ×1.0; *solve* moves income and order for every badly placed country; *neglect* hurts and heals; possible gain follows need (rank > 0.7); books balance to the cent; 60 years, 196 countries, three shocks: no senseless value; loops < 1 |
| **S2 Whole country** | simulation | all acts and conditions, prices, jobs, trade, opinion, parties, votes, elections, states without elections | Ten real programmes within a factor of two of their real cost; ten-year changes as spread as in real life (within 1.5×); start election returns today's seats in every parliament with data; opinion explained by causes; replay 2000–2018 on held-out countries explains clearly more than the catch-up rule alone (13%; the prototype reaches 10% alone, 17% together) |
| **S3 Governments** | simulation | matter, options, composed options, forecast, ministers | Same trouble, 195 governments: no answer above 30%; no instrument above 20% of all choices; advice differs between ten unlike countries; the spread between countries after ten years is within 1.5× of the real one |
| **S4 World** | simulation | interests, offers, treaties, organisations, forces, war | Repeating a visit gives nothing; a deal both sides clearly gain from is found if it exists, and nobody signs against own interest (port of `research/talks`); cutting a budget does not remove an army next month; average war in the range of the published study |
| **S5 Situations** | simulation | hazards, stages, texts taken over from events | No situation changes opinion or money except through the state; each can be ended by more than one way; none starts where its cause is absent |
| **A1 Form** | AI | law page with slots, lists from `view.ontology`, questions only from the engine, no model needed | All 30 recorded laws can be entered by hand; a wrong reading is mended by one click per slot |
| **A2 Reader** | AI | model proposes the slots; see [ai.md](ai.md) | Bars of `research/ai/CRITERIA.md` on new unseen messages. Not reached → the page says "please check", never acts by itself |
| **A3 Talks** | AI | terms and argument read from the player's answer, engine values them | No offered term lost without a word (200 unseen answers); same |
| **A4 Voice** | AI | Sentences with gaps for ministers, parties, states, filled from `view.facts`, by character, mood and history | No sentence twice within a game year; every claim comes from a fact; 200 samples read by hand. A model only if one passes the voice part of `research/ai` without a single wrong claim |
| **UI1–3** | whoever owns the stage | Pages of [architecture.md](architecture.md) §13 on `view` only | No `sim.s[` in `app/` or `ui/`; screenshots looked at; 60 pictures a second while a month runs |
| **6 Join** | both | old `sim/` deleted, packaging with model, tuning | 1.6 GB peak for the whole game on Windows, macOS, Linux with 4 GB RAM and no graphics card; month ≤ 0.5 s felt; 20 whole games of 20 years without a dead end |
| **7 Locked test** | AI | `ideas.txt`, once | as in `CLAUDE.md` |

The old engine stays in the game until S2 and UI1–2 are done; then the switch is made in one step. The two never feed one game together.
**First decision point after S1**: if the probes do not pass, stop there. S1 has no pages, so it cannot show whether it *feels* like governing; that can be judged only with UI1. And S1 does not show that the world is realistic; S2 does.

## What each session owns

| | Simulation session | AI session |
|---|---|---|
| Files | `game/core/`, `tools/data`, `game/data`, probes, pages for matters, money, people, politics, world | `app/mind.gd`, reader, law page and talks page, `tools/mind`, `research/ai`, packaging of model and server |
| Promises | `view.*` and `command.*` never change meaning without a new version; every refusal has a reason as a fact; a term that it does not know is returned in `unread`, never dropped | delivers only `reading`; adds no number the player did not write; game is complete with AI off; no call blocks the picture or the month |
| May not | read model output, know prompts, parse text | touch state, decide sizes, direction or consent, put claims in texts that are not in `facts` |
| Shared | `contract/` (change = both agree, recorded examples first), `text.gd`, memory budget: game 500 MB, AI 1,000 MB, reserve 100 MB | |

**When they disagree** about a law: the recorded example decides, not either side's tests.

## Risks

| Risk | How likely, how bad | What to do | Instead |
|---|---|---|---|
| No small model reads laws well enough | **Seen**, see [ai.md](ai.md) | A1 first: the game never depends on it. Player confirms slots | Larger model for PCs that have more memory, as an option; the limit of 1.6 GB stays for the default |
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
