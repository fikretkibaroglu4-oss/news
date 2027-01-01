# Simulation audit

Living document. Nothing here is implemented; the owner reviews first. Progress and next steps: [continue.md](continue.md).

**Versions.** A = before the overhaul (`9f88884`). B = committed stage 1 (`d18a350`). C = uncommitted edits, kept as `tools/audit/stage1-uncommitted.patch`: proposals, not findings. Unless stated, a finding holds in A and B.
**How it was measured.** `tools/audit/probe.gd`, copied to `game/tests/` of a clean checkout: `godot --headless --path game -s res://tests/probe.gd -- MODE ARGS`. Modes: solve, cure, match, repeat, caps, answers, advice, cover.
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
Every policy and measure adds a new copy, whether it repeats, renews, expands or replaces. The only brakes are waiting times and the limits of F6. Sums in B after advice: order up to +83 (Nigeria), honesty +75 (India), approval +45. Real differences between kinds of decision are not represented. *(per-measure table: see R1 below)*

### F6 Limits hide the stacking (2)
`SimEconomy.diminish` squeezes sums above a limit. **These limits are older than the overhaul** (A: growth 0.9 to 2, jobs 35% of the usual rate, approval 14, order, honesty, freedom 24, budget 6). In B the limit on order bites in 97% of months in Nigeria and takes away 30 points; on approval in 75%. They are not wrong in size so much as a cover for F1, F2 and F5.
In C I tightened them from historical figures (order +14, later 8; honesty and freedom ±10, later 8), then removed them. Full list of such devices: F12.

### F7 Advice that does not look at the country (1)
In A and B the responsible minister gives the **same** advice on a request in ten very different countries in 100% of 7,300 cases, because `SimCabinet.advice` weighs only convictions, plus a random error for weak ministers (`blur`). In C the country counts (same in 55%), but a second minister objects in only 15% instead of 80%: my rework made them more alike. Neither is right.

### F8 All governments think the same (1)
195 governments given the same trouble (`answers`): jobs → all start works; budget → all cut spending; unrest → all send police or do nothing. Identical in A, B **and C**: weights by country in C do not change the choice, because one remedy beats the other on paper everywhere. Wars and sanctions in A and B start by dice and hostility, without cost, aims or chances of success. C weighs these, and starts two to three times as many wars (10 and 9 new ones in ten years against 4 and 2): unproven.

## Repeats, measured (R1)

*To be filled from `repeat`.*

## Still to investigate

See [continue.md](continue.md).
