# What S1 should do, written before it runs

Committed before the engine exists (2 January 2027). Follows [../review/s1-acceptance.md](../review/s1-acceptance.md); its numbers in brackets. Changes after the first run are listed at the end with the reason. **H** = must hold, **E** = must be explained, **R** = report only.

## Bars, and where each comes from

| Bar | Value | From |
|---|---|---|
| Books | error ≤ 10⁻⁹ of the month's flow in every month; sum over 60 years ≤ 10⁻⁹ of the sum of flows, and not of one sign throughout | precision of doubles (s1-acceptance) |
| Split | ten steps against one: difference ≤ 10⁻⁹ of the quantity | same |
| Repeat, save, same seed | exactly equal, every number of the state | nothing was added, so nothing may differ |
| Half step | mean distance to the full-step run ≤ the standard deviation between seeds, for each quantity, at 10 and 30 years | s1-acceptance |
| Memory | state ≤ what leaves room under 2 GB (1.6 when this was written); reported in MB | owner |
| Nothing impossible | no negative heads, staff, buildings; no share outside 0–1; no NaN or infinity | definition |

Everything else is an expectation or a report.

## Must hold (H)

1. [1] The same law again: whole state identical after 120 months, for each of the four acts, in 196 countries.
2. [1] `change` with more places, money or people changes cost, staff and reach. Split of one expansion into ten on the same day: identical.
3. [2] Books: every account's balance changes by exactly what it received minus what it paid; all claims sum to zero; state debt equals what its lenders hold; output equals what is spent on it and what is earned from it; heads change by births, deaths and moves only; staff leave one place and arrive in another.
4. [3] Nothing impossible in 196 countries over 60 years, ten seeds, and under every shock of 7.
5. [4] Same seed and commands: same state. Saved and loaded in the middle: same state. A try-out before a step changes nothing.
6. [5] No country code in `game/core/*.gd`. A figure nobody publishes is unknown in every answer, also if a stand-in is needed inside; then it is marked.
7. [6] `game/` outside `game/core/` is byte for byte as before; `tools/check.py` passes as before (85 tests, 109,235 checks).
8. Door for AI: an act, argument, unit or countable thing the core does not know comes back by name and is not carried out; a try-out with incomplete instruments answers instead of failing.

## Must be explained (E)

**Problems move alone [8].** Each condition is moved by one tenth of its distance to the best tenth of countries, both ways, everything else held.
- Each direct consequence moves the way its link says. 196 of 196 countries.
- Each condition reaches people or the state's money within 20 years. None may reach nothing.
- All solved at once: child deaths fall and lives get longer everywhere. I expect **more** pension and, after about 15 years, more workers; the state's balance gets *worse* in countries with generous pensions and better where unemployment and poverty cost much. No sign demanded for income.
- Better schooling shows in income only after the pupils work: nothing in the first 5 years, most after 25.

**Neglect [9].** Health, school, safety and road money cut by 30% for 20 years, then restored.
- First two years: little. Staff leave within months to a few years, buildings over decades, so schools and safety slide first, roads last.
- Recovery takes at least as long as training (health about 4 years, schools 3, police under 1) and for roads decades. Cohorts badly schooled stay badly schooled for life: income does not come back in full within 20 years.
- The saved money lowers the debt. In countries whose lenders charge for risk it is possible that a cut pays at first.

**Countries differ for reasons [10].** For each instrument, before running:

| Instrument | Possible gain depends on | Carried-out share depends on | So I expect |
|---|---|---|---|
| Health staff | present staff per head, child deaths | integrity; free trained people | large where staff is thin, but slow: pool is small there |
| Teachers | pupils per teacher, children out of school | same | same |
| Cash for the poor | number below the line, gap | registration | nothing in rich countries, costly or impossible in the poorest |
| Tax on tobacco | share who smoke, price elasticity | integrity | fewer deaths after 10–20 years, not before; revenue first |
| Ban on tobacco | share who smoke | inspectors, integrity | part hidden, revenue lost, sellers lose |
| Roads | present stock against people | integrity | output up after years, demand at once |

A gain that is the same everywhere needs a reason.

**Loops [7].** Every loop with money and debt is listed in [loops.md](loops.md) with what ends it. Expected to run away, and to be ended by their cause: debt and interest (ended by lenders who do not lend, then by bills not paid, then by a settlement); poverty and births in low-income countries (ended by schooling, slowly or not at all). Expected *not* to return: countries pushed past what lenders carry.

**Shocks [7].** Worst year of output in the data since 1990 for each country, and all countries at once; 60 years. Some countries recover their path within ten years, some lose level for good (capital not built, staff not trained, debt). If *all* recover fully or *none* does, the cause is to be found.

**Quiet run [7].** 60 years without decisions. I expect debt to **rise** in most ageing countries (pensions promised by today's law), to fall where growth and inflation are above interest. The prototype let debt fall by 25 points without a cause; here every point must be attributable to a line.

**Half step [7].** As in the bars.

**Every `clamp`, `min`, `max`, threshold** is listed in [limits.md](limits.md) as definition, protection of arithmetic, or stand-in, by a script that fails when the code holds one that is not listed.

## Report (R)

- [11] Every link of grade C or D at the low and high end of its range: which signs in the tables above turn around.
- [12] Replay from 2000 on, same code, beside two plain rules fitted on other countries ("who is behind catches up", "nothing but the world trend"), on held-out countries, with bootstrap intervals. Also growth, debt, births, heads. Ten-year spread beside the real one. I expect heads and births to be good, child deaths fair, order, homicides and integrity poor: nobody predicts those.
- [12] Countries whose debt the lenders' rule refuses at the start, beside the countries really in default. Nothing in the rule was fitted to that list.
- [13] One month, one try-out of four years, memory.

## Changes after the first run

The expectations above were not changed. The **core** was, after results were seen. That makes the replay and the quiet run less independent than they look: I had seen them before these changes. Each change has a cause outside the result it improved, except where marked †.

| Changed | Why | Seen in |
|---|---|---|
| Fall of births stops at 1.4 children | 73 country-decades below 1.5 children: mean change +0.02. A trend without end led to countries without children | quiet run |
| Four tenths of migration last, the rest fades within 7 years | measured in UN series; one year's flow (war, oil) was carried on for 60 | quiet run |
| Years of school from UNDP to 2025 instead of Barro and Lee to 2010 | the start was 15 years old | reading the sources |
| Roads taken out of know-how when it is measured | counted twice | reading my own code |
| Killings on a scale with 0.3 added | small countries publish 0; the old scale gave numbers below 0 | possible |
| Lenders look at debt minus what the state owns; expect part of past growth; believe who pays little † | the rule refused Japan, Norway, Singapore on the first day. The belief list is now partly fitted to what lenders do, so it is **no independent test** any more | start |
| Momentum: what was getting better goes on for about ten years | measured on other countries (child deaths 0.45 of the trend, births 0.29) | replay |
| World trade closes; being dear counts against others only | everybody sold more abroad at once | books of the world |
| Interest answers strain at once, homes put off spending, prices rise faster when nobody is left to hire † | the world swung for decades. Sizes from studies, but I looked for them because of the swing | quiet run |
| Foreign debt does not grow with prices at home | Angola: 1,300% of output | replay |
| Pupils do not work at the same time | counted twice | moved |
| Pensions 0.4 to 0.6 of social protection by age of the country | flat three fifths gave young countries pensions nobody draws | reading the start |
| Goods and buildings of ordered places counted once | counted twice: expansions cost too much | tools |
| What smokers spend (0.15 to 0.08 of what homes spend, if all smoked); hidden smoking and child work fall by halves, not exponentially, with inspectors | 0.15 was judgement and twice the European accounts; exponentially, a few thousand inspectors ended smoking altogether | tools |
| Limits for laws nobody could carry out (taxes of 900%, 10¹⁵ inspectors) | the state became no number | extreme |
| Numbers, lists and shares are checked at the door; a change is done whole or not at all | `NaN`, `"20"`, `"children"` broke a country | my own probes at the end |
| Poverty, "who gains" and income limits in laws look at what money buys | a tax on goods or customs looked free for the poor | trying each tax by hand at the end |
| Nobody spends more on tobacco than all they live on | a tax of 10¹⁶ percent broke the state | extreme |
