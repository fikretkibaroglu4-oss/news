# What I checked, and what holds

Checked independently on 1 January 2027: code read, probes of the earlier sessions run again, own probes, data and studies looked up. Version B is the committed game (`55c3fd7`).
**Grades**: *verified* = I ran it or read it in code; *observed* = one experiment; *estimate*; *assumption*; *untested*.

## The earlier sessions' findings

| Claim | My result |
|---|---|
| Solving every problem of Nigeria changes no figure (F1) | **Verified.** 21 circumstances set to perfect: largest difference 0.015 in ten years. Cause in code: `SimLife.value` is read only by `needs`, `desk`, `minds`, `war` |
| The reward ignores the problem (F2) | **Verified**, but the yardstick "reward must follow need" is too simple: weak states really do gain less from some measures |
| Same advice everywhere (F7) | **Verified.** Identical in 100% of 7,300 cases; second minister objects in 80% |
| All governments think the same (F8) | **Verified.** Jobs → works 195 of 195, budget → cuts 195 of 195, unrest → police 175 |
| The world stands still (F15) | **Verified.** In ten years honesty unchanged in 195 of 195, freedom in 186, arms in 192 |
| Events touch no problem (F9) | **Verified.** 146 events, 427 options, one of them changes a circumstance |
| Repeats stack (F14), limits hide it (F6), nothing wears out (F10) | Cause **verified** in code (timed copies in `mods`, `diminish`); numbers of the session not all run again |
| Foreign wars by dice, army = (economy × share)^0.75 (F13) | **Verified** in code |
| Player's laws have the same size in every country; one number for four questions | **Verified** in code (`society.json`, `SimMade`, `chance()`) |
| The untouched model understands nothing (0 or 1 of 18) | **Misleading.** That test also asked for a format the model had never seen. In a plain format the same model gets 10 of 36 unusual orders (17 with 8 bits), judged by hand. Understanding is weak, but not zero |
| Training raised 0 to 9–10 of 18 | Plausible, not repeated. It fits: training taught the format |
| Patches and limits of version C | Not taken over. They treat results, not the cause |

Both sessions' proposals agree with each other and, in the main line, with mine: instrument → condition → figure → people. I found these parts wrong or missing:
1. *Every start is a resting point.* False: child deaths fell in 94% of ten-year windows. Without world trends the world is dead or falls behind.
2. *Reward must follow need.* See above.
3. *One forecast for all governments* as the cure for equal answers. In my trial it made them more equal.
4. *Trial slice of three subjects inside the old game.* Old and new effects in one game cannot be judged. Slice yes, but beside the game.
5. Nobody asked who loses by a measure, what happens when nothing is known about a thing, or how the game is played when the model fails.

## New findings

| | Grade |
|---|---|
| N1 The effect language itself is the fault. Nearly all content, other governments, wars and players' laws speak it. So no repair at the edges | verified |
| N2 The pages read the state directly in 68 places and call 266 functions of the simulation. That is the real cost of a new core | verified |
| N3 One random stream for everything: each new dice roll changes every game, so changes cannot be compared cleanly | verified |
| N4 Shared growth links plus debt run to infinity without lenders who stop lending. Lenders in the sum ended it in the prototype, which also has written limits, so "no caps needed" is **not shown** | observed |
| N5 Weak states carry out less, so good institutions help least where they are most needed | observed in prototype |
| N6 An instrument allowed to push a result directly beats all honest ones | observed |
| N7 "Engine counts everything" fails where no data exists: who owns the water, number of second homes. My trial gave every country the same bill | observed |
| N8 Party positions alone put most votes near half. Discipline and bargaining must decide | observed |
| N9 V-Party gives positions for 118 of 155 parliaments (62 with two thirds of the seats) by plain matching; its licence is not clear | verified, licence open |
| N10 An army's start can be derived from spending since 1990 for 165 countries, 150 of them with 20 or more years of figures; missing data and war losses need marked estimates | observed |
| N11a A replay of 2000–2018 was possible and nobody had done it: cause-and-effect links as written explain 4% of the differences between countries, "who is behind catches up" 13%. With catching up built in, 10%, and 17% together | observed |
| N11 No model that fits the memory limit reads laws reliably. See [ai.md](ai.md) | see there |
| N12 A published page about a model says little: BotPsy's tool-use score doubles its parent's, yet it reads our messages no better than its parent, with reasoning, without, or as tool calls | observed |

## Real world, for calibration

`research/data/real_changes.txt`, World Bank, all ten-year windows since 2000: order ±4.8 points (nine in ten below 13.8), honesty ±4.1, freedom ±3.3, child deaths −3.2% a year, doctors +1.9% a year, births −1.1%, extreme poverty −5.1%.

| Link | Source | Use |
|---|---|---|
| Health spending → deaths of small children, −0.25 to −0.42 | [Bokhari, Gai and Gottret 2007](https://econpapers.repec.org/RePEc:wly:hlthec:v:16:y:2007:i:3:p:257-273) | −0.33, A; the authors warn it may be too large |
| Public capital → output, 0.106 | [Bom and Ligthart 2014](https://econpapers.repec.org/RePEc:bla:jecsur:v:28:y:2014:i:5:p:889-916) | A |
| Democracy → income, about +20% in 25 years | [Acemoglu and others 2019](https://www.nber.org/papers/w20004) | B, contested; not yet in the prototype |
| Income shock → civil conflict | [Miguel, Satyanath and Sergenti 2004](https://doi.org/10.1086/421174) | sign A |
| War → about −10% output, +20% prices | [The Price of War, 2026](https://doi.org/10.1257/aer.20241355) | check for S4 |
| More police → less violent crime | Chalfin and McCrary 2018 | sign only; **size not verified here**, its hosts are blocked |

## Could not be reached

`www.cepii.fr` (distances, trade gravity), `ghoapi.azureedge.net` (WHO), `www.parlgov.org`, `docs.wfp.org` (cost of school meals by country), two hosts of papers. None decides anything here. Needed later: trade by pair of countries for S4, parties' positions after 2019.
