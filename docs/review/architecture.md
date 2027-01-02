# Proposed architecture

**Owner, 2 January 2027: new core, same shell, and the end of Alpha 1.0 saves are approved as a direction.** Everything that concerns AI or how words become laws (parts of §4, §9, §10, §13) is **not** approved and stays open. Details may change where S1 proves them wrong. Nothing of it is in the game yet. Marks: **[run]** seen in a prototype here (`research/`), **[data]** checked at the source, **[est]** estimate, **[open]** untested.
Findings behind it: [findings.md](findings.md). AI: [ai.md](ai.md). Order of work: [roadmap.md](roadmap.md).

## 1. Verdict

**Replace the simulation core. Keep the shell around it.** Not a repair, not a new game.

| Option | For | Against | Judgement |
|---|---|---|---|
| Repair the present core | Every step playable | The fault is the language effects are written in: `{metric, shift, months}`, used by 427 event options, all policies, other governments, wars and laws by players. As long as it exists, a decision pays points and a problem is scenery. Two sessions tried brakes on top; each brake made a new fault (F5, F6, F14, F18) | No |
| Selective rewrite, old and new effects side by side | Fewer deleted lines | Two causes for every figure, so neither can be tested; a solved problem counts twice or not at all | No, except as scaffolding that never ships |
| **New core, same shell** | One chain for 196 countries, testable without UI or AI. Map, interface parts, data tools, saves container, tests infrastructure stay | About 5,000 lines of `sim/` and nearly all content are rewritten; 68 direct reads of the state in the pages have to go | **Yes** |
| Everything new, interface included | Clean slate | The map, type, lists, charts and menus are the good part. No finding speaks against them | No |

| Keep | Change | Remove |
|---|---|---|
| Globe and map, `ui/` parts, menus, sound, search, sources page | `panels`, `offices`, `draft`: same look, built around matters and laws, reading through one interface | `impact.gd`, `SimEconomy.diminish`, `mods` with written points |
| `tools/data` and its sourced files | More tables (§4), one format, unknown stays unknown | `passing(dispute)`, `SimMade` sizes, areas and reach, `society.json` shares |
| Save container, autosave, versions | Columns by name, real migration | Event deck that pays rewards; `council`, `needs`, `minds`, `cabinet` tables of fixed answers |
| Determinism, trying out in a copy, named causes | One random stream per country, system and month, so threads and new features do not change a game | 3 decisions a month: replaced by what really limits a state (§7) |
| Audit probes as acceptance tests | Ported to the new core | Tests that only pin the old numbers |

## 2. One chain

```
law, budget line, building, treaty, order   = instrument in force (the only way in)
   │ carried out by: money paid, staff, capacity, reach            → money book
   ▼
services and stocks (wear out, take years to build)
   ▼
conditions people live in  ◄── world trend, neighbours, accidents
   ▼                    ╲
output, prices, jobs     people by age, income, place: what changed for me?
   ▼                          ▼
money of the state       opinion → parties, streets, elites → who governs, what passes
   ▲                          ▼
   └───────────── governments choose instruments (player's the same way)
```
Rules that no module may break:
1. **Nothing writes a condition, an opinion or an output directly.** Instruments act on money, services, rules, prices, ownership. When I broke it once, a curfew that pushed order directly beat better answers in the prototype **[run]**.
2. **Every instrument has someone who loses or pays.** Without that, one free good law becomes everyone's first choice (free press in 85 of 196 countries **[run]**).
3. **Same rules for all 196.** The player's country has more *shown*, not more simulated. No names of countries in code.
4. **Money and people are counted, behaviour is estimated.** What leaves one account enters another. Estimates carry a grade (§5).
5. **Unknown is a value.** It is shown, never replaced by zero or by an average without saying so.

## 3. Parts and who owns what

One direction only: `app → ui → view → core → data`. AI hangs beside `app` and talks to `view`, never to `core`.

| Module (`game/core/`) | Owns | Reads |
|---|---|---|
| `tables` | Loads data once: numbers, sources, grades, links, catalogue | – |
| `state` | Columns and lists (§4), save, load, migrate, copy one country | – |
| `people` | Cells: births, ageing, deaths, moves, work, income | conditions, accounts |
| `accounts` | Budget lines, taxes by base, debt, lenders, prices, output, jobs, trade | people, conditions, instruments |
| `conditions` | The one equation over services and circumstances | accounts, instruments |
| `instruments` | Life of every instrument: draft, vote, start, carrying out, change, end; counting reach and money | people, accounts, politics |
| `opinion` | What each cell notices and thinks; parties, elections, streets, elites | people, conditions, accounts |
| `governments` | Agenda, options, decision, for 196 states; advice by ministers is the same function | all, by forecast |
| `world` | Relations, interests, treaties, organisations, trade shocks, sanctions | governments, accounts |
| `forces` | Soldiers, equipment, readiness, wars | accounts, world |
| `situations` | Crises and occasions that grow out of the state | all |
| `why` | Shares of causes, runs without one decision, the record | all |
| `view` | The only door: queries and commands (§9) | all |

Each about 150–400 lines of static functions over the state, as today **[est]**. GDScript stays: see §11.

## 4. Data

**State.** Not a dictionary of dictionaries but columns, one `PackedFloat64Array` per quantity with one entry per country (or per country × cell, × party). Lists of plain records for things that come and go. Everything is in one object that can be copied for one country alone.

| Block | Content | Size |
|---|---|---|
| Country columns | about 60 quantities: 30 conditions, 10 services, 20 accounts | 196 × 60 |
| Budget | 15 lines of spending and revenue as published today **[data: 196 countries]** | 196 × 15 |
| People | 5 ages × 5 fifths of income × town or country = 50 cells; per cell: heads, share at work, income, mood, memory of the usual | 196 × 50 × 5 |
| Parties | seats, support per cell, positions, in government or not | about 900 rows **[est]** |
| Relations | trust, trade, grievance per pair that matters, not all 19,110 | sparse |
| Lists | instruments, treaties, organisations, situations, wars, forces | records |
| Causes | filtered share per cause and condition, player's country only | small |

About 1–2 MB in all **[est]**; the prototype needs 88 KB for 26 variables **[run]**.

**Instrument** (a record; the same for a prepared reform, a player's law, a foreign government's law, a duty from a treaty):
```
id, country, origin {player|government|treaty|situation}, title, text (player's words, kept but never read by the core)
kind      law | value | programme | building | one_off        what it is; what "again" does follows from what is added (money, staff, reach, time), not from the kind
matter    the condition it is meant for (agenda), may be none
measures  [ {act, who: set of cells + filter, what: base, amount {value, unit, per}, funding, only_if, except} ]
stage     draft → tabled → passed | rejected → starting → in force → ended;  since, until, review
carried   share really carried out this month (capacity, money, staff), never fixed at the start
```
**Acts**, few and general. A law is one or more of these; nothing else exists:

| Act | Counts | What follows | Who loses |
|---|---|---|---|
| give / tax | base × share × amount | income of cells; base shrinks as people react | payer |
| provide (staff, goods) | hours and goods at local wages and prices | a service grows, over months | budget; other users of the staff |
| price | spending on the good | cheaper for buyers; shortage unless someone pays | sellers or state |
| forbid / require / permit | who does it × who obeys | less or more of an activity; part moves out of sight | those who did it, cost of checking |
| own | value and staff of the thing | profit and decisions change hands | old owners, lenders' trust |
| decide (institutions) | – | who may decide, for how long, who checks them | those who decided before |
| inform | reach | attention and habit, small, fades | – |
| promise abroad | the other acts, owed to another state | obligation that can be broken | trust |

**Bases**: the closed list of what can be counted in a country: people by cell, 12 kinds of household spending (ICP 2021, 162–165 countries **[data, AI session]**), branches, tax bases, budget lines, pupils, staff, soldiers, homes, land, trade by partner. Each value has unit, year, source, kind: *measured, modelled by publisher, estimated, unknown*. Anything a player names that is not in the list is stored as *a part of* something that is, with a range. The list is closed; what can be said about it is not.

**Links** are data, not code: `target, driver, weight, grade, source` (44 in `research/core/links.json`). Adding one needs a source and goes into the list of loops (§12).

## 5. Conditions: one equation

Levels on the log scale, shares on the log-odds scale, as distance `z` from a country's own start:
`z += ( Σ weight·z_driver + instruments·carried + world trend·t + catching up·(usual level of countries like this − own level) − z ) / pace + luck`

Why this form: the same effort closes a share of what is left, so Burundi gains more than Germany without a rule that says so, and no ceiling has to be written **[run]**: gain follows need with rank correlation 0.66–0.95 for eight of twelve instruments. It also splits exactly into causes, since it is linear in `z`.
- **Services wear out.** Money only keeps them; 20 years of 30% less cost Germany a quarter of its doctors and 7% of income, Nigeria's child deaths rise, and recovery takes years **[run]**. Today: nothing changes (F10).
- **World trends** from real figures: child deaths fell in 94% of all ten-year windows, by 3.2% a year **[data]**. Starts are not resting points.
- **Money is arithmetic, not links.** Output: lasting level from conditions (roads 0.106, meta-analysis), demand around it, catching up. Debt, interest, lenders who stop lending, spending that then cannot be paid, settlement. With lenders in the sum the runaway stopped **[run]**, but the prototype still has written limits (debt cut at a fixed level, bounds on interest, inflation and growth) and its check of values had gaps: [open.md](open.md).
- **Tested against history** **[run]**: started in 2000 with real figures, incomes and health spending, asked for 2018, judged on countries not used for fitting. Share of the real differences between countries explained, average of 13 conditions:

  | | prototype | "who is behind catches up" alone | both |
  |---|---|---|---|
  | links only | 4% | 13% | 13% |
  | with catching up inside (one number for all, first value tried) | 10% | 13% | **17%** |

  Without catching up and luck our countries moved up to fifty times too alike. With them, ten-year changes come near real ones: honesty 3.1 (real 4.1), freedom 3.8 (3.3), order 6.5 (4.8), fine dust 2.0 (2.2), idle youth 2.4 (2.6). Child deaths, homicides, clean water are still poor. **Five sixths of what really happened stay unexplained, so the game must never claim to foresee**: it shows ranges. Some of the catching up is noise in the start values.
- **Grades**: A experiments and reviews of them; B within countries over time; C between countries; D judgement. Shown to the player as "well known / likely / our assumption". Most links are C or D, and will stay so.

Four instruments (inspectors, open books, free press, curfew) help **less** where need is greater, because weak states carry out less. That is a trap real states are in, not a fault, so the audit's "reward must follow need" is replaced by: *the possible gain follows need, the carried-out part follows the state.*

## 6. People, politics, elections

- **Opinion** per cell: change in its own income, work and prices, conditions weighed by who is touched (pensions by the old, schools by parents), what it believes in, how much it hears of the matter. Judged against what people have got used to, so gains fade and losses are remembered **[run]**. Delayed harm is felt late, so a ruinous law can be popular first.
- **Parties** have positions (economy, order, welfare, immigration, faith, gender; anti-elite; clientelism). Source: V-Party, 178 countries to 2019 **[data]**; simple matching by name covers 118 of 155 parliaments in the game, 62 with two thirds of the seats. Licence unclear (see risks). Elsewhere: the party's own ideology tag, or *unknown* and then only government or opposition counts.
- **Votes** party by party, each as a block with a price: what its voters gain, its position, coalition duty, deals, what it gets in return. My trial with a smooth formula per party put most laws near 50% in most countries **[run]**, which is mush: discipline and bargaining must carry this, not distance alone.
- **Elections**: support per cell → votes → seats by the country's system. Start fitted so that the election of the start date returns today's seats.
- **States without free elections**: power rests on a few groups (security forces, party, owners of the main export, clans) whose share is at stake; streets can rise when many are discontent and order is weak. Same data structure, other weights.
- **Four answers instead of one number**: *possible* (base, staff, legal power), *affordable* (money book and lenders), *liked* (by group), *passes* (by party).

## 7. Governments, player included

Tried three ways on 196 countries **[run]**:

| Choice by | Result |
|---|---|
| need and belief | 111 sets of instruments in 196 countries, but ignores consequences |
| one forecast for everyone | short horizon kills schools and clinics; one free law wins 85 of 196 |
| **matter first, then forecast** | 13 matters taken up, 12 instruments used, none above 20% of choices, 119 sets; nine beliefs in Brazil give three different answers or none |

So: (1) each month some governments review; the graver a matter and the more it slides, hurts their voters or is in the news, the likelier it is taken up. (2) Options for this matter from the catalogue, plus composed ones: an act, a base, a group, an amount, built from the same grammar players use. (3) Forecast over a term in a copy of that country. (4) Choose by belief, interest, cost, who loses; drop what nobody lends for or what would bring them down. One seed, first attempt, judgement weights.
- **Ministers** are step 2–4 with their own beliefs and errors. That is why advice will differ by country and person (today identical in 100% of 7,300 cases, F7).
- **What limits a government**: money, time of parliament, staff to carry out (many reforms at once are each carried out worse), and trust. Not a number of clicks.

## 8. World, war, organisations, situations

- **States have interests** computed from the state: who they sell to, who threatens whom, who holds their debt, kindred regimes, old grievances. An offer is a list of acts; both sides value it with the same forecast that they use at home, plus trust that it will be kept. The engine finds the counter-offer. In a trial with eight kinds of terms, 1,500 random offers gave 24% yes, 45% a counter-offer, 9% a wholly different proposal, 22% no, and never a signature against one's own interest **[run]** (`research/talks`; the sizes are judgement). Words never change the value; a good argument works by naming an interest that the other side really has.
- **Treaties are instruments with two owners**, a check whether they are kept, and a price for breaking them.
- **Organisations** are data: members, what they may decide, how they vote (unanimity, weighted, one state one vote, veto), budget share, duties. UN, EU, NATO, AU, IMF, WTO, OPEC and others run on the same few rules. A decision becomes an instrument in every member.
- **Forces are stocks**: soldiers, equipment in four classes that wears out over decades, readiness paid monthly. The start follows from 30 years of spending: tried for 165 countries **[run]** (`research/data/forces.py`): a believable order (USA, China, Russia, India, Saudi Arabia, Britain …), and Poland with half its budget still has its tanks next month, where today's formula leaves 59% at once. Wrong where figures are missing (Cuba, North Korea, Turkmenistan) and where a war has destroyed much (Ukraine, Syria, Yemen), so those need an estimate that is marked. War has an aim, consumes stock, kills and moves people, destroys services. Check against the average of real wars: about 10% less output and 20% higher prices ([The Price of War](https://doi.org/10.1257/aer.20241355)).
- **Situations** replace the event deck: small state machines. They *start* by a hazard that the state sets (bad water → outbreak; debt → run on the bank), *change* the state (deaths, destroyed roads), put a matter on the agenda, and *end* when it is dealt with. They offer no rewards. Every answer is an instrument, also the one the player writes. Of the 146 events, those that fit become texts of situations; the others go.

## 9. Interfaces

Plain data only (numbers, texts, lists), versioned. **The path from words to an instrument is open** until the AI investigation is finished and the owner has decided; `view.ontology`, `view.draft(…, reading)` and the `reading` format below are examples, not a contract. Firm for S1 is only what [continue-simulation.md](continue-simulation.md) lists under "The door for AI".

| Call | Gives |
|---|---|
| `view.figures(country, names)` | value, unit, trend, source, grade, or unknown |
| `view.matters(country)` | conditions by gravity: who suffers, since when, causes, what is in force |
| `view.why(country, name)` | shares of causes |
| `view.without(instrument)` | how things would stand without it, from a second run of this country |
| `view.ontology(text)` | nearest bases, groups, acts, institutions (for AI and for the form) |
| `view.draft(country, reading)` | instrument, counted ranges, four answers, **questions the engine really needs answered**, what is assumed |
| `view.offer(from, to, terms)` | accept, refuse or counter-terms, with reasons as facts |
| `view.facts(subject)` | short true statements with numbers: the only thing AI may put into words |
| `command.propose / change / end / send / end_month` | id of a job; result by signal |

*Withdrawn as a contract, kept as an example:* `reading` is what AI or a form could deliver, with no size that the player did not write:
```json
{"measures":[{"act":"give","who":{"text":"every child up to 14","set":{"age":[0,14]}},"what":{"text":"a hot lunch on school days","base":"meal"},
  "amount":{"value":1,"unit":"meal","per":"school day"},"paid_by":null,"when":null,"only_if":null,"except":null}],"unread":[]}
```
**Who runs where.** The core runs on a worker thread and owns the state. Pages read a finished copy made after each step (1–2 MB). Commands queue. AI is another process; if it is absent, slow or wrong, nothing in the core waits.

## 10. Examples, start to end

Numbers from `research/law/out.txt` and `research/core/results/` **[run]**; sizes of behaviour are mostly judgement.

1. **"Every child up to 14 gets a free hot lunch on school days."** One reading, 163 countries: 0.06% of GDP in South Korea, 0.09% Germany, 0.3% Nigeria, 1.3% Burundi (9% of what its state takes in). Burundi's poorest fifth gains 10% of its income, Germany's 0.6%. Burundi can carry out about half of it. Cost per child: about $1,030 in the USA; the real programme spent [$17.2bn on 4.6bn lunches](https://www.ers.usda.gov/topics/food-nutrition-assistance/child-nutrition-programs/national-school-lunch-program), about $670 a year of federal money alone.
2. **"Anyone living on less than 3 dollars a day gets 50 dollars a month."** Germany: nobody qualifies, the page says so. Brazil: 0.3% of GDP. Nigeria: 21% of GDP, four times what the state takes in: *not possible*, and the page offers what is: a smaller sum, fewer people, or a lender. Today the same law has the same size everywhere.
3. **"Bread may cost no more than 70 percent of today's price."** Cheaper on paper, a third less on the shelves, the poorest lose. *With the state paying the difference*: 0.5% of GDP in Germany, 1.0% in Nigeria, 18% of what that state takes in. One added half sentence changes the law, so the reading must not lose it ([ai.md](ai.md)).
4. **"Nobody under 16 may have an account on social media."** 6 million young Germans, 0.01% of GDP for checks, *effect on health: no agreed evidence*. It is carried out, liked by some and disliked by others, and no figure moves by decree.
5. **"The state takes over the water companies and pays a third of their value."** The trial gave 4% of GDP *in every country*, the very fault we want to remove, since no table says who owns the water today. So: value *unknown*, a range, and the real bill when it happens. An honest limit.
6. **The same law again.** In force already and nothing added: nothing changes **[run]**. Expanding it is a real change; the prototype cannot do that yet. Today honesty rises from +1.8 to +10.5 by repeating.
7. **Cutting health by 30% for 20 years.** Little to see in year one, the money is there. Germany then has 46 doctors per 10,000 instead of 60. Who cut is long out of office **[run]**.
8. **Talks.** Kenya opens its market to Ethiopia and wants gas at a fixed price. The engine values both sides in thousandths of their own output: bad for Ethiopia. It looks for the smallest change that both would sign and answers "with joint patrols on the border, yes". If Ethiopia trusts Kenya little (0.4), what comes later is worth less, and it offers something else: patrols for a power plant. The USA offering a power plant for a base gets 15 different answers from 195 states: 75 yes, 29 no, the rest want visas, an open market, arms or a loan. AI only reads the terms and puts the answer into words.

## 11. Speed, memory, platforms, saves

| | Measured here | Budget |
|---|---|---|
| Month, 196 countries, governments by matter and forecast | 47 ms in the last run on a quiet machine, 34 ms in an earlier one (26 variables, 44 links) | 500 ms on a weak PC, on the worker thread |
| One country-month | 17 to 26 µs quiet, up to 96 µs busy | forecast of 4 years ≤ 10 ms |
| State | 88 KB | ≤ 2 MB, save ≤ 1 MB packed |

The full core is four to six times the prototype **[est]**: about 150–300 ms here and perhaps 0.5–1 s on a weak PC, without blocking the picture. If measured worse: review fewer governments a month, then move `conditions` and the forecast (about 300 lines) to C++. Not before, since it means building for every platform.
Memory with AI and platform state: [ai.md](ai.md), §5.
**Saves**: header, then columns *by name* and lists. A new column gets its start value, an unknown one is dropped with a note; a file of every released version stays in the tests. Saves of Alpha 1.0 end here (approved): the game says so plainly and leaves the file alone. Same seed and same commands give the same game on one platform; between platforms the last digits of `exp` and `log` may differ **[open]**.

## 12. How it stays right

Full list with reasons: [s1-acceptance.md](s1-acceptance.md). In short:
- **Must hold**: books balance, nothing impossible, same seed gives the same game, same rules for all, clicks without added means do nothing while real expansion counts.
- **Must be explained**: loops may reinforce themselves, problems may improve one thing and harm another, neglect may heal or not. Expectations are written first; surprises are traced, not tuned away.
- **Reported**: replay 2000–2018 (`probe.gd replay`, `replay_fit.py`), spread of ten-year changes (`research/data/real_changes.txt`), sensitivity to assumed links, speed.
- The earlier loop test (factor 0.9951 a month) covered links between conditions only, not money. As a bar it is withdrawn: a value above 1 means "look at this loop", not "wrong".

## 13. Interface and use

The look stays. What changes is what pages are about:
- **Matters**, not figures: a page per problem with how it stands, who suffers, why, what is in force, what ministers and parties want, and *write a law*. Figures lead there.
- **Laws in force**: the book of everything in force, with cost, carried-out share, effect so far ("without it"), change, end.
- **A decision page** shows who gains, who pays, by when, how sure; four answers; never "+2.5 approval".
- **The same page for laws by hand**: each slot (who, what, how much, unless) is a button with a list from `view.ontology`. The game can be played in full without AI, and a wrong reading is mended in one click instead of a new attempt.
- **Month report**: what changed and which cause, five lines. Nothing else interrupts.

## 14. What I changed after attacking it

| Objection | Result |
|---|---|
| "Starts are resting points" makes a dead world | True. World trends added |
| Feedback loops will explode without caps | They did (NaN everywhere). Lenders who stop lending ended it, together with written limits that remain in the prototype. Loops that feed themselves are wanted; what ends them has to be a cause |
| One forecast for all makes governments wise and equal | True. Matter first, beliefs, losers |
| A direct push on order is harmless | False. Rule 1 |
| Everything counted, so nothing is the same everywhere | False where no data exists (example 5). Ranges and *unknown* |
| Party positions decide votes | Only with discipline and bargaining (§6) |
| The links carry the world | Only a small part: 4% of real differences over 18 years. Catching up and luck added to design and prototype: 10%, or 17% with the plain rule beside it. Ranges shown |
| The prototype is realistic | No. Debt sinks by 25 points over 60 quiet years for no good reason; curfews and a free press are still chosen too often. Solving everything in Nigeria lifted order from 17 to 87, far too easy; with catching up it is 24 to 50. Shapes are right, sizes are not calibrated |
| 50 cells are too few | Enough for income, age, place. Not for regions, faiths, ethnic groups, which decide politics in many states. Kept out until there is data; a real gap |
