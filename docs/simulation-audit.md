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
In C I tightened them from historical figures (order +14, later 8; honesty and freedom ±10, later 8), then removed them. All such devices: F15.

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

### F15 Limits, floors, odds and waiting times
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

## My own work, judged plainly

- **Stage 1 (B) is not finished.** It improved debt, slumps and sizes by country. It left the core fault untouched, and `impact.gd` partly made things worse: effects got *more precise* without getting more *true* (F2). Calling it "done" in the progress note was wrong.
- **In B, blindly taking advice wins 86% of elections, careful play 9%** (192 games, two seeds). That is the most damaging result for the purpose of the game: thinking does not pay.
- **C is a pile of repairs.** It makes results look better (advised 77%, careful 59%, few games) by stopping stacking and by limits and fitted odds. It does not make problems matter.
- Hundreds of tests check that effects match their descriptions. None checked that a problem exists or gets smaller.

**Does the game do what it is for?** It should let you govern a real country, understand its problems and live with what you did. At present it does not. Country data is rich and the accounts are careful, but choices are payments in points, problems are decoration, and the best way to play is to click every offer.

## Still to investigate

See [continue.md](continue.md).
