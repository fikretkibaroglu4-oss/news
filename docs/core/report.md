# S1: what it does, and what it does not

2 January 2027. Same order as [../review/s1-acceptance.md](../review/s1-acceptance.md), failures first. "Seen" = published series. Tests that pass say that the engine does what it is meant to do, **not** that the world works that way. For that only the replay speaks, and it speaks with reserve.

## In short
- The engine is sound: books close, laws do not pile up, nothing impossible appears, every change can be traced to causes.
- As a forecast it is **only partly better than simple rules**. For heads it beats both, clearly. For water it beats both, narrowly. For births, power and order it beats "the world's trend goes on" but not "who is behind catches up". For child deaths, adult deaths, killings, road deaths, honesty and growth **it beats neither**. For debt it is much worse than both.
- It is a better game core than the old one because consequences have causes and sizes have sources, not because it knows the future.

## What failed or is weak

1. **Debt goes its own way when nobody governs.** With the laws of 2026 kept for 60 years, 137 of 196 states fail to pay at some time, 149 with chance; 7% of countries a year. China is among them within ten years: it spends 33% and takes 25% of output in the series used. This is arithmetic of unchanged laws, not a forecast, but a player who does nothing will see a world of defaults. With a plain rule that brings deficits down (`care=1`) it is 54 to 57 countries in 60 years, 1.1 to 1.4% a year. **Other states need a government before this core can carry a game.** That is not in S1.
2. **Countries that fail early and should not**, in runs with a cautious government: Singapore, Ivory Coast, Brunei, Bahrain among others. Likely causes, not each checked: no oil and no state funds' income beyond what is published, assets of the state unknown for 111 countries.
3. **Slumps heal too fast.** After a blow three times the usual deviation (median 8% of output), all but half a percent is back a year later, and 0.9% is missing after ten. After real financial and political crises several percent stay missing (Cerra and Saxena 2008). Missing here: banks, failing firms, skills lost out of work. 120 of 196 are within 1% after ten years; 8 are more than 2% below after forty.
4. **Growth runs out.** From 1.7% a head in the first ten years to 0.7% after year 30. Taken apart: machines 0.8, then 0.2; schooling and jobs 0.5, then 0.4; roads 0.2; know-how 0.05 throughout. The core has **no progress of its own in the world's know-how**, because after taking out schooling and roads the series of 1990 to 2019 show none for the average country. Whether that holds for 60 years is open, and it decides how rich the world of a long game is. I did not put in a number to make it look better.
5. **Years swing too much over the long run**: deviation of yearly growth 4.6 points in the median country over 60 years (seen 3.5), because of the many defaults; 3.6 when somebody governs.
6. **More teachers works nearly alike everywhere**: 6.2 to 6.3% more staff after three years in the lower half of countries, for an order of 20%. I announced that such sameness needs a reason. The reason is missing data: length of training and number of trained people out of work are the same judgement for all.
7. **Two signs are not known.** The studies do not rule out that more health staff does nothing for deaths of adults (range 0 to −0.25, used −0.06). At that end, side effects decide, and deaths go slightly *up* in 18 of 20 countries. Whether more income means fewer or more births turns with the size of one link, and roads, cash and tobacco tax change the sign of births with it. The game should show both as open.
8. **The rule for lenders is no longer tested independently.** I let lenders believe countries that pay little interest. Its list of countries beyond the rule is plausible (AGO ARG BHR BOL COG ERI GAB GRC LBN LBY MWI PSE SDN SGP SOM SSD VEN YEM: mostly states in real trouble, Singapore is wrong), but I had seen it before the last change.
9. **Water reaches neither people nor money in 19 rich countries, road deaths in 3**, within 20 years. Nearly everybody has clean water there; the effect is below what is counted.
10. **One figure in six is a stand-in** from similar countries. Marked, never told, but used.
11. **Customs fall wholly on homes.** Firms that use imported parts and exporters pay nothing; 5 points cost homes 4.3% of what they can buy, which is probably too much for them and too little for the rest.
12. **Killings have no upper end.** With chance, one country in a hundred stands above 150 per 100,000 after 60 years. The highest ever published is 138 (El Salvador), for a short time.

Missing altogether: prices and wages as such, exchange rates, banks, oil and farming, energy and climate, war, other governments, votes, pension reforms that are already law. 30 of the 36 links between conditions are from single studies, patterns or judgement (15 B, 12 C, 3 D; 6 A).

## 1 to 6: must hold

`python3 tools/core/check.py`: 151 statements hold, none fails (six minutes on four processors).

| | Result |
|---|---|
| The same law again | nothing changes, all four acts, 196 countries, 120 months, exactly |
| Split in ten on one day | identical |
| Books | worst error 10⁻¹⁴ of the flow, 60 years, two seeds |
| Nothing impossible | 196 countries, 60 years, ten seeds, two more with disasters |
| Absurd laws (900% tax, 10¹⁶ dollars each, 10¹² inspectors) | nothing breaks, one country in five tried for each law; 8,300 laws by chance in three worlds of 30 years |
| Repeat, save and go on, try-out before a step | exactly equal |
| Country codes in the core | none |
| What the core does not know | comes back by name; 24 senseless laws and 9 senseless changes do nothing. **Found only by my last probes**: before them, a `NaN` from outside broke a country |
| Somebody bears every tax | tax of 5 points on pay, goods, imports: people can buy 4 to 5% less after a year. **Also found only at the end**: all tests had passed while customs and taxes on goods left the poverty figure and "who gains" untouched, because both looked at money spent and not at what it buys |
| Old game | 85 tests, 109,235 checks pass, the same as before; no file in `game/` outside `game/core/` is changed; three missing `.uid` files, which Godot writes itself, were added (`mind`, `memory_player`, `spoken`) |

**The old game's screen test fails now and then on GitHub**, not because of the core: `Out of bounds get index '0'`, in about half of the runs on this branch and on `claude/ai-research`, which changes nothing in `game/`. It passed in all runs on `claude/architecture-review` and in 13 of 13 runs here. Cause not found, line not known (the log shows only the message). Left alone, because the playable game is not to be touched in S1.

## 7: loops, shocks, half steps, quiet years
- Loops and their ends: [loops.md](loops.md). Bounds: [limits.md](limits.md), 102, of which 10 stand in for something unknown.
- **Half steps**: no quantity differs more than chance does (bar 1, five seeds, 30 years).
- **Quiet years.** Growth a head 2026 to 2036: mean 1.7% without and 1.8% with chance, deviation between countries 2.1 with chance (seen 1990 to 2019: 1.8 and 1.8). From year 30 to 60 it is 0.7%, see failure 4. People: 8.76 billion in 2036 (UN 8.88), 9.39 in 2050 (9.66), 9.62 in 2060 (9.97), 9.6 in 2086 (10.3): **lower than the UN**.

## 8: problems move alone
- Each of 13 conditions moved a tenth of the way to the best tenth: all 36 links push the way they say in 196 of 196 countries.
- Everything solved at once: output a head +97% in the median country after 30 years (5% of countries +5%, 5% +495%), people +1%. Fewer workers at first, −8%, because pupils stay in school. Debt is **higher in 95 of 196** after 30 years: longer lives cost pensions. Solving problems is no free lunch here.

## 9: neglect and repair
30% less for health, schools, safety and roads for 20 years, then as before; medians.

| Year | 2 | 10 | 20 | 22 | 30 | 40 |
|---|---|---|---|---|---|---|
| Teachers | −30% | −31% | −31% | −4% | 0 | +1% |
| Health staff | −16% | −16% | −16% | −5% | 0 | 0 |
| Roads | −4% | −15% | −23% | −20% | −13% | −8% |
| Child deaths | +2% | +4% | +6% | +5% | +4% | +3% |
| Output | −2% | −1% | −3% | −1% | −3% | **−4%** |
| Debt, points | −5 | −33 | −58 | −57 | −38 | −23 |

As expected: staff go first, roads last; the generation badly taught costs most after the money is back. Not expected: output is hardly hurt for 20 years, I take it because lower debt makes money cheaper; not taken apart. Health recovers in about four years, which is the length of training I put in, so it proves nothing.

## 10: tools, each for 20 years

| Tool | Half of all countries lie between | Follows |
|---|---|---|
| Health staff +20% | deaths of children −0.09 to −0.30 per 1,000 after 10 years | child deaths at the start (−0.82) |
| Teachers +20% | children out of school −3% of their number after 10 years; output −0.5 to 0% after 20 | honesty (0.49) |
| Cash, a tenth of usual pay, to all below 3 dollars a day | poverty 0 to −3.5 points after 3 years; debt 0 to +10 points | poverty (−0.95) |
| Tobacco half dearer by tax | smokers −16% everywhere; adult deaths 0 in year 1, −1.8 to −3.4% after 20 | smokers (−0.99) |
| Ban on tobacco, 2,000 inspectors in every country, large or small | smokers −47 to −84%; adult deaths −6 to −15% after 20; debt +1 to +5 points | smokers (−0.72) |
| Roads +30% | output +0.4 to +1.1% in year 1, +2.3 to +3.1% after 20 | nothing found (−0.02) |

Teachers cost more than they bring within 20 years in half of all countries; the gain comes when the pupils have worked for decades. In 5% of countries health staff or teachers end *below* the start I take it because the added debt ends in default; not checked one by one. Smokers stop alike everywhere because one elasticity is used for all.

## 12: replay from 2000 to 2019
Same engine, started in 2000, each country judged with sizes estimated **without** it. Error as part of the error of two plain rules; in brackets 90% of draws of countries. Below 1 = the core is better.

| | Against "trend goes on" | Against "who is behind catches up" |
|---|---|---|
| People | **0.67** [0.57, 0.75] | **0.68** [0.60, 0.75] |
| Births | **0.83** [0.76, 0.90] | 0.98 [0.95, 1.02] |
| Water | **0.87** [0.83, 0.92] | **0.96** [0.93, 0.99] |
| Order | **0.88** [0.80, 0.96] | 1.08 [1.05, 1.12] |
| Power | **0.93** [0.87, 1.00] | 1.02 [0.97, 1.08] |
| Honesty | 0.97 [0.93, 1.03] | 1.01 [0.99, 1.04] |
| Growth | 0.99 [0.85, 1.15] | 1.07 [0.95, 1.20] |
| Road deaths | 1.02 [0.98, 1.03] | 1.09 [1.05, 1.23] |
| Killings | 1.03 [1.00, 1.06] | 1.00 [0.97, 1.04] |
| Child deaths | 1.04 [0.98, 1.10] | 1.06 [1.01, 1.12] |
| Adult deaths | 1.04 [1.00, 1.07] | 1.06 [1.00, 1.12] |
| Debt | 1.62 [1.09, 2.45] | 2.54 [1.94, 3.38] |

School attendance: too few countries with data at both ends.

- **Child deaths is the disappointment**: I expected "fair". The real fall was larger (−0.67 against −0.54 in logs) and differed between countries for reasons the core does not have; vaccines, nets and AIDS drugs paid from abroad are my guess.
- **Debt**: nobody reacts in the replay for 20 years, real governments did. 23 states fail in the core, among them Japan and Thailand.
- **Not a clean test.** Staff for order and test scores are from later years, for want of older ones. I saw replay results before some changes (listed in [expectations.md](expectations.md)). Studies used for the sizes were written with these same decades in view.

## 13: cost
On one of four processors of this machine (a server, not a player's computer), nothing else running:

| | |
|---|---|
| Start | 96 ms |
| One month, 196 countries | 62 ms |
| One law tried for four years | about 20 ms |
| State in memory | 1.5 MB |
| What the process grows by | 3 MB, 7 MB at the highest |
| A save | 0.8 MB |

Memory of game and small model together peaked at 1,210 MB in the last review ([../review/ai.md](../review/ai.md)). The core would add about 7 MB: well under 1.6 GB. That is a **sum, not a joint measurement**: shell, core and model have not run together yet. 62 ms a month is a visible hitch if it runs on the thread that draws; it should run on another one.

## Judgement on my own work
What I would defend: one row for a country, books with two ends, staff that must be trained, laws that say what shall be, explanations that add up, lenders instead of a debt ceiling. What I would not: any claim that the sizes of second-round effects are right; the pace after slumps; anything about states with oil. The first thing to do next is a government for other states (even a plain rule), then prices with banks. Before that, two weeks of play by a person will find more than my tests did.
