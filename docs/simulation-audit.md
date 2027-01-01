# Simulation audit

Living document. Nothing here is implemented; the owner reviews first. Progress and next steps: [continue.md](continue.md).

**Versions.** A = before the overhaul (`9f88884`). B = committed stage 1 (`d18a350`). C = uncommitted edits, kept as `tools/audit/stage1-uncommitted.patch`: proposals, not findings. Unless stated, a finding holds in A and B.
**How it was measured.** `tools/audit/run.sh setup`, then `tools/audit/run.sh B MODE`; modes, patches and raw results are on the branch `claude/simulation-audit-backup`, explained in its `tools/audit/README.md`.
**Severity.** 1 = breaks the idea of the game, 2 = clearly wrong results, 3 = local or cosmetic.

## The core problem

The simulation has two halves that hardly touch.

- **Figures**: nine numbers (growth, prices, jobs, budget, approval, order, honesty, freedom, arms) plus debt. Decisions push them directly, by written amounts, for a written number of months.
- **Circumstances** (`sim/life.gd`): 28 published facts such as murders, poverty, doctors, clean water. Decisions push them separately.

Circumstances decide which events and proposals appear. They never act on the figures. So a decision pays out a reward and, next to it, moves a number nobody feels.

## Findings

### F1 Solving a problem changes nothing (1)
Every circumstance in Nigeria (21) set to perfect on day one: no figure differs by more than 0.015 points in ten years (B, `solve`). Nothing outside `needs`, `desk`, `minds`, `war` reads `SimLife.value`, and those read it only for conditions and nuclear weapons.
Cause: effects are written from decision to figure, not decision → condition → figure. Affects all social, health, education, crime, justice, housing, environment policy.

### F2 The reward ignores the problem (1)
100 decisions in 196 countries (B, `match`): the benefit where there is **no** problem and where it is **grave** has a median ratio of 1.00. Correlation of benefit with need: median 0.0, negative for 47, above 0.5 for 17. Health care helps *more* where health is good (6.4 against 5.0), anti-corruption offices more where there is little corruption.
Cause: `impact.gd` (new in B) scales by exposure and state capacity, seldom by the problem. What it does read is the **published** circumstance of 2024, never the current one, so progress does not feed back.

### F3 Problems that cannot be solved, and some that vanish (1)
Ten years of every answer at every chance (B, `cure`; how bad, 0 to 1):

| Never moves | Gets worse | Vanishes too fast |
|---|---|---|
| ageing 0.68 → 0.68, farming hardship 0.71 → 0.71, energy imports 0.40 → 0.40, dependence on oil exports 0.73 → 0.73, courts 0.63 → 0.65 | immigration 0.89 → 1.00 | inequality 0.88 → 0.00, health (Sudan) 1.00 → 0.04, pollution 0.73 → 0.00, women 0.68 → 0.01 by one law, private debt 0.68 → 0.00 |

Ministers therefore propose the same answers for ever (integration courses in Germany: 8 times in 10 years, problem still 1.0).

### F4 Wrong or missing measures (1 to 2)
| Problem | Measured by | Why it is wrong |
|---|---|---|
| Integration | share born abroad | size of a group, not how it fares; courses *raise* it |
| Hardship in farming | share working on farms | a job, not hardship; cannot move |
| Energy dependence | published trade of 2024 | power plants built in the game do not count |
| Ageing | share over 65, births | never changes; population grows at a fixed rate whatever births and migration do |
| Women’s chances | seats in parliament | one narrow sign; jobs and pay missing |
| Housing | share living in slums | nothing where rents are the problem (rich countries) |
| Schooling | literacy | says nothing above 95% |
| Poverty | extreme poverty | absent in rich countries, though policies there claim to answer it |
| Cyber attacks | nothing | no sign at all: unknown in all 196 |
| Disasters | deaths in one year | one bad year marks a country for good (Czechia 1.0) |
| Unrest | the order figure itself | symptom taken for cause |
| A region that wants to leave | nothing | "More power for regions" calms everyone by 5 points for five years |

Unknown in many countries: fighting 148 of 196, crime 28, poverty and inequality 38, smoking 32 (`cover`).

### F5 Repeats are all treated alike (1)
Every policy and measure adds a new copy, whether it repeats, renews, expands or replaces. The only brakes are waiting times and the limits of F6. Sums in B after advice: order up to +83 (Nigeria), honesty +75 (India), approval +45. Real differences between kinds of decision are not represented. Measured per decision in F14.

### F6 Limits hide the stacking (2)
`SimEconomy.diminish` squeezes sums above a limit. **These limits are older than the overhaul** (A: growth 0.9 to 2, jobs 35% of the usual rate, approval 14, order, honesty, freedom 24, budget 6). In B the limit on order bites in 97% of months in Nigeria and takes away 30 points; on approval in 75%. They are not wrong in size so much as a cover for F1, F2 and F5.
In C I tightened them from historical figures (order +14, later 8; honesty and freedom ±10, later 8), then removed them. All such devices: F18.

### F7 Advice that does not look at the country (1)
In A and B the responsible minister gives the **same** advice on a request in ten very different countries in 100% of 7,300 cases, because `SimCabinet.advice` weighs only convictions, plus a random error for weak ministers (`blur`). In C the country counts (same in 55%), but a second minister objects in only 15% instead of 80%: my rework made them more alike. Neither is right.

### F8 All governments think the same (1)
195 governments given the same trouble (`answers`): jobs → all start works; budget → all cut spending; unrest → all send police or do nothing. Identical in A, B **and C**: weights by country in C do not change the choice, because one remedy beats the other on paper everywhere. Wars and sanctions in A and B start by dice and hostility, without cost, aims or chances of success. C weighs these, and starts two to three times as many wars (10 and 9 new ones in ten years against 4 and 2): unproven.

### F9 Events talk about problems they do not touch (1)
146 events, 427 options (B). No event is triggered by a circumstance; only one option text changes one (insurgency). "Prisons over capacity" leaves prisons as they were, "Teams to schools for vaccination" changes no health figure, "Help first-time buyers" no housing. Typical payment: 2 approval now and a figure for 20 months (median). Many triggers are proxies or plain chance: housing trouble = income above 26,000, ageing = population growing slowly.

### F10 Nothing wears out, and cuts are felt in the wrong places (1)
Twenty years without any decision (B, `neglect`): doctors, water, power, internet, literacy, road deaths stay exactly where they were in Germany and Nigeria. Cutting health, schools and building to the bone for 20 years: Nigeria keeps every doctor and every pupil; Germany loses a third of its doctors, child deaths go from 4 to 18 per 1,000 (a level of poor countries, not plausible either), and roads do not get worse. Yet income falls 34% and order by 23: the figures are punished by written amounts, not by what broke.

### F11 People do not exist as people (2)
Population grows by a fixed rate. Germany after 20 years: 83.7 million, 23.7% over 65, whether births are 1.36 or 2.1 and whether the share born abroad is 20% or 58% (B, `people`). Migration adds nobody to the country; a third of the population can arrive without one job, flat or taxpayer more.
Bug, A and B: the ceiling on births (2.1) is applied to the present value, so 84 countries fall to 2.1 in the first month (Somalia from 6.0). Same with doctors (Greece, Cuba, Monaco) and women in parliament (Rwanda, Cuba, Nicaragua).

### F12 Diplomacy is a list of payments (2)
The same visit every time it is allowed: +9 relations the first time, +46 after ten years, no occasion, no subject, no boredom. The same aid parcel: the other state ends 9 points more orderly and +72 friendlier, whatever it needed. A trade deal is worth +0.82 growth to Nigeria and Brazil with any large partner, a ceiling rather than a result. Partners accept by a constant, relations, size and trust; what the deal does for *them* is not asked.

### F13 Armies appear and vanish with the budget (2)
Strength = (economy × arms share)^0.75. Double the budget and the army is 1.68 times as strong the same month; halve it and it is gone. No stock, no readiness, no losses. War costs a flat −3 growth and −2 budget whoever attacks whom.

### F14 Repeats, measured (1)
104 policies and measures in two countries (B, `repeat`, no dice). Of 204 effects on figures, 155 last longer than the waiting time, so copies overlap. Highest point when repeated at every chance against done once: median ×3.1 (Germany), ×3.6 (Nigeria).

| Decision | Once | Every time | What it really is |
|---|---|---|---|
| Equal rights, freedom | +1.7 | +11.4 | a law: passing it again changes nothing |
| Lobbying register, honesty | +1.8 | +10.5 | a law |
| Raise the pension age, budget | +2.2 | +6.4 | a step: can go further, each step at a growing price |
| Basic income, order (Germany) | +1.0 | −24.7 | a programme; the second copy pays everybody twice |
| School programme, growth (Nigeria) | +0.5 | +1.3 | a programme; renewing keeps it alive, only a larger one adds |

And the opposite fault: a **single** act is gone after 15 years (median 2 to 3% of its peak left), laws included, though nobody repealed them. So the game forces repeats to keep a law alive, then pays for them as if they were new.
C renews instead of stacking (median ×1.1). That stops the abuse but treats every decision as a renewable programme: a law still fades, and a real expansion is impossible. **My patch is not good enough.**

### F15 The other 195 countries mostly drift (1)
Ten years, one seed (`moved`, `others`, `ties`, `touch`). "Push" = all that moved a figure, without the pull back to its usual level.

| System | What moves it in B | Judgement |
|---|---|---|
| Growth | 45% noise, 20% world demand and oil, 19% own state, 8% partners and sanctions, **3% own government** | drift with real links to debt, order, trade |
| Prices | 39% noise, 18% oil, 34% own state, 2% own government | same |
| Jobs | 98% own growth and its war | follows growth, nothing else |
| Budget, debt | 69% own state, 13% noise, 8% own government | the best part: debt, interest and growth do interact |
| Approval | 98% own state | real, but ends in nothing: a lost election sets it to 54 and changes no policy |
| Order | 92% own state, 8% war | moves little: typical change in ten years 0.4 to 0.7 points |
| Honesty | **nothing at all**, unchanged in 195 of 195 | frozen |
| Freedom | events and wars only, unchanged in 186 | frozen |
| Arms spending | war only, unchanged in 192 | frozen |
| Living circumstances | nothing; they exist for the player only | frozen |
| Population | fixed yearly rate | a clock |
| Diplomacy among them | 10 of 18,915 pairs changed by more than 5 points | frozen; treaties and sanctions appear between few |

102 of 195 governments take no decision at all in ten years (A: 144, C: 120); the other 93 share nine standard answers. Half of all decisions are "starts a programme for jobs".
Changing one thing for good in Poland, Brazil, Kenya and Vietnam: honesty −25, freedom −30 or arms spending +3 (as the new normal) lead to **no** change in anything else after five years, except 1.7 approval for freedom. Debt +40 and order −25 do spread (growth −0.6 and −1.0, interest, prices).
In C honesty moves (43 countries), always by one programme in quiet times: movement, not independent life.
**Answer: no.** They react as economies, in one shared pattern plus luck. They do not act as states.

### F16 War ruins a country for ever (2)
Two years of war, then peace (B, `after`, `war`; Georgia and Pakistan, 3 seeds): the economy goes on falling against the same world without the war, −15 to −53% and −61 to −73% after 13 years. Cause: dear borrowing → larger deficit → more debt → dearer borrowing. Nobody governs in this test, but there is also no rebuilding, no aid, no catching up, and a rescue that does not end the spiral. Real countries often recover part of the loss.

### F17 Real data: what it can and cannot tell (method)
Links between countries are **not** causes. Checked twice: between countries, and inside countries over five years with the world trend removed (`within_countries.py`, World Bank 1996 to 2023; standardised, * = more than twice its error).

| Public order goes with | Between countries | Inside countries |
|---|---|---|
| Deaths in fighting | −0.39* | −0.37* |
| Honesty | +0.48* to +0.64* | +0.16* |
| Income | +0.46* (without honesty) | +0.16* |
| Murders | −0.03 | −0.16* |
| Unemployment | −0.02 | 0.00 |
| All of it explains | 72 to 84% | 16 to 25% |

- Comparing countries overstates honesty and income about three times, and hides murders. My first reading, "murders do not matter for order", was wrong.
- The game lets joblessness drive order (−0.7 a point). Neither comparison supports it.
- Child deaths: income and clean water hold up inside countries, electricity does not.
- Even the second column is association: a third cause or the reverse direction stays possible, and honesty, freedom and order come from the same family of expert indices.
- **Rule.** Every link gets a grade: A experiment, natural experiment or review of such studies; B inside countries over time; C between countries; D judgement. Only A may set a size. B may support a direction and bound a size. C and D are marked as assumptions, in the data file and in the game’s notes. The literature search for A has **not** been done yet.

### F18 Limits, floors, odds and waiting times
| Device | Since | Judgement |
|---|---|---|
| Limits on sums (F6) | A | hide stacking; not needed once programmes have a size |
| Tighter limits on order, honesty, freedom; loss limits −35/−30; budget 16 | C, mine | arbitrary, set to match history; removed; do not bring back |
| Limit on growth from events (1.5 point-years) | C, mine | written for a benchmark; remove once events act on conditions |
| Limit on lenders’ fear | C, mine | partly real (rescue, default end a panic), but the number is arbitrary |
| Election odds fitted to the real share of leaders who survive | C, mine | fitting an outcome, not modelling voters; replace by voters in stage 2 |
| Order gains × 0.35 to 1.5 by size of the problem | C, mine | right idea, wrong place: a multiplier on a reward, not a condition |
| Approval wears off (25%), repeated gifts × 0.35 | C, mine | half real (habit); the second number is arbitrary |
| Waiting times 10 to 90 months | A | real for elections, budgets and building; for everything else a brake on stacking |
| Limits on single causes in `SimEconomy.step`, partners −2.5 to 1, sanctions 5 | A, B | a few are physical (shares, trade), the others cover missing links |
| Three decisions, three events a month | A | attention of a government: fair, and a matter of play |
| Rounds, rest times, 40% gate for foreign governments | A | speed and rhythm; not a model of anything |

### Cross-check over the three versions
| | A | B | C |
|---|---|---|---|
| F1 `solve`, Nigeria: largest difference | not above 0.015 | 0.015 | 0.015 |
| F2 `match`: median link of benefit to need | 0.0, every decision the same everywhere | 0.0, 17 of 100 clearly linked | 0.15, about a third clearly linked |
| F10 `neglect`: roads, water, power, pupils after 20 years of cuts | unchanged | unchanged | unchanged |
| F14 `repeat`, Nigeria: overlapping effects | ×3.1 | ×3.6 | ×1.1 |

C is a little better on F2, by a multiplier on the reward. It leaves F1 and F10 untouched.

## How the systems feed each other now

- Works: demand, oil, interest, debt, budget → growth → jobs → approval → order → growth. Trade partners → growth. War → nearly all figures.
- One way only: figures → circumstances (weakly) → events, proposals, pages. End.
- Missing: circumstances → anything. Honesty, freedom → economy, budget, trust. Arms spending → budget at the start level, lasting strength. Population, age, migration → work, taxes, care. Government change → policy. Relations between others → their trade, arms, treaties.

## Severity at a glance

| | Finding | Versions | Extent |
|---|---|---|---|
| 1 | F1, F2 benefits without problems | A, B, C | all 92 policies and measures, all levers and projects |
| 1 | F3, F4 wrong or stuck measures | A, B; C partly mends | 12 of 32 problems |
| 1 | F5, F14 repeats | A, B; C renews all | 155 of 204 effects |
| 1 | F7, F8 actors think alike | A, B, C | 5 ministers, 195 governments |
| 1 | F9 events leave the problem alone | A, B, C | 426 of 427 options |
| 1 | F10 no decay | A, B, C | all circumstances |
| 1 | F15 others frozen | A, B, C | 195 countries, 6 of 12 systems |
| 2 | F6, F18 limits; F11 people; F12 diplomacy; F13 arms; F16 after war | A, B, C | as named |

## My own work, judged plainly

- **Stage 1 (B) is not finished.** It improved debt, slumps and sizes by country. It left the core fault untouched, and `impact.gd` partly made things worse: effects got *more precise* without getting more *true* (F2). Calling it "done" in the progress note was wrong.
- **In B, blindly taking advice wins 86% of elections, careful play 9%** (192 games, two seeds). That is the most damaging result for the purpose of the game: thinking does not pay.
- **C is a pile of repairs.** It makes results look better (advised 77%, careful 59%, few games) by stopping stacking and by limits and fitted odds. It does not make problems matter.
- Hundreds of tests check that effects match their descriptions. None checked that a problem exists or gets smaller.

**Does the game do what it is for?** It should let you govern a real country, understand its problems and live with what you did. At present it does not. Country data is rich and the accounts are careful, but choices are payments in points, problems are decoration, and the best way to play is to click every offer.

## Proposed design

**One chain for every country: instrument in force → condition → figure → people and politics.** It replaces payments; it is not a layer on top.

1. **Conditions for all 196.** The 28 circumstances become part of every country’s state, next to the figures. Each moves at its own pace toward a level that follows from income, institutions, age, fighting and the instruments in force. Services wear out when money stops. Unknown stays unknown: no invented value, the link rests.
2. **Benefits come from conditions.** A decision may touch a figure directly only where it truly does: money, demand, taxes on prices, the reaction to the decision itself. All else passes through a condition. Starting figures already contain starting conditions, so only the change counts (the game does this for wars already).
3. **A programme closes a share of what is left.** A second one works on the remainder. Scope shrinks by itself; no limit needed.
4. **One list of instruments in force**, with kind, size, start, money. Levers already work this way and are the model. Policies and measures on the same subject join the same instrument (about 26 groups of doubles, such as police reform and the police lever).

| Kind (of 92) | Repeat | Renew | Expand | Replace |
|---|---|---|---|---|
| Law, rule (30) | nothing: it is in force | not needed; lasts until repealed, works as well as the state enforces it | a stricter version | repeal, or a new law on the same matter |
| Value: tax, wage, pension age (14) | nothing | not needed | a further step, each costs more support | set back |
| Programme (35) | nothing while it runs | keeps it alive; condition decays without it | more money, reaches more people | another programme on the same condition works on the remainder |
| Building (2, and 12 projects) | a second site, if there is need | upkeep | larger | – |
| One-off: sale, payment, amnesty, emergency (11) | only if there is something left to sell, relieve or settle | – | – | – |

A genuinely different measure on the same problem adds, through step 3. Waiting times stay only where the world has them: votes, budgets, building, notice periods.

5. **Actors: one forecast, different judgement.** All ask the same function what follows (`SimEffects.estimate`, run through conditions). They differ in what they want (voters, clients, party, duty), what they believe, what they may do (money, parliament, courts, currency), how far ahead they look, what they know. No random mistakes. The opponent gets a programme and attacks conditions people feel. Voters judge what changed for them (stage 2).
6. **Other countries use the same instruments and conditions**, reviewed in turn, a few each month. A new government brings other priorities. People move between countries and are counted in both. Relations follow interests, so they change without the player.
7. **Arms are a stock**: bought slowly, worn out, lost in war. Rebuilding after war is an instrument with need, money and helpers.

**What becomes of C.** Keep: study and extreme tests, real yardsticks, same world for all styles, ministers judged by duty and country, no random error, war weighed by aims. Rewrite: renewal, lenders, foreign priorities. Drop: gain multiplier, event limit, fitted election odds, wear numbers.

**Alternatives turned down.** Patch numbers decision by decision: 92 decisions and 427 options, and the fault returns with the next one. A separate society model beside the present one: two truths, double upkeep.

## Order of work

1. **Trial slice**: health, safety and fighting, integration, for all 196 countries, with instruments in force for the decisions on them. Everything else untouched. Then stop, measure, owner judges. If it does not play better, the design changes before more is built.
2. Remaining conditions and decisions; events act on conditions; limits go one by one as their cause is modelled.
3. Ministers, opponent, voters, parties.
4. Other governments, population, relations, arms, rebuilding.

## Costs, limits, risks

- Speed: a month takes 30 ms in A, 37 in B, 53 in C. Thirty conditions for 196 countries, worked out in full: 3.4 ms. Forecasts by 195 governments cost more; unknown until the slice.
- Evidence for sizes is thin. Many links will be honest assumptions. Within countries, known causes explain a quarter of the changes in order: much will stay uncertain, and the game should say so.
- Rewards come later and depend on the country. Less satisfying at once; the screens must show the condition moving, or play gets worse.
- Loops can run away. They need damping from real causes, not limits.
- All decisions and event options need a mapping by hand. Saves of 1.0 and of stage 1 end.
- The AI session writes effects on figures in `SimMade`. It needs the new form; `SimNeeds.survey` and `SimEffects.estimate/apply` keep their names. To be agreed before step 1.
- Data: poverty, crime, fighting unknown for 28 to 148 countries; years differ.

## How to tell whether it worked

Written down before building; results are reported whatever they are.

| Question | Test | Now | Failure if |
|---|---|---|---|
| Do problems matter? | `solve` | 0.015 points | figures stay the same |
| Is a measure worth more where it is needed? | `match` | correlation 0.0 | no clear link for most |
| Do laws stack? | `repeat` | ×3 to ×6 | more than ×1.0 for laws |
| Can problems be solved, and come back? | `cure`, `neglect` | 5 stuck, none decays | any stuck without a real reason |
| Do others live their own life? | `moved`, `touch`, `ties` | 6 of 12 systems frozen | frozen systems remain |
| Do actors differ for reasons? | `answers`, `advice` | one answer for all | same answer whatever country and belief |
| Is it plausible? | past episodes **not used for building**, five-year changes against real ones | 7 to 14% of changes beyond 98% of reality | misses are explained away or clipped |
| Is it worth playing? | owner plays the slice; study of styles | clicking every offer wins | choices do not change the country visibly |

Which style wins is a result, never a target. One or two seeds were used for most numbers here; the large effects are clear, small differences are not proof.
