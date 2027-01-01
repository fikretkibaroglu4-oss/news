# Player-written laws and talks: confirmed faults, model results, proposed architecture

Living document. Only what was measured, with where to find it. Raw outputs: `tools/mind/runs/`. Started 1 January 2027.
**Verdict today: the feature does not deliver.** The model misreads most unusual proposals, and the engine gives absurd results even for perfect readings.

## 1. The model (diagnostic set: 18 unusual messages, `game/tests/strange.txt`, never trained on)

Same pipeline, same settings, 2 threads, training paused. "Right" means the draft says what the player meant; judged by hand, strictly.

| | Untouched, our prompt | Untouched, form explained and examples shown | Step 200 of 919 | Step 400 | Step 600 |
|---|---|---|---|---|---|
| Draft right | 0 | 1 | 4 | 9 | 9 |
| Partly right | 0 | 4 | 6 | 7 | 5 |
| Wrong, or nothing usable | 18 | 13 | 8 | 2 | 4 |
| Statement pairs told apart (40, half by luck) | 32 | same model | 29 | 33 | 33 |
| of them with both answers right | 5 | same model | 0 | 12 | 17 |
| Time of one answer: half within, slowest | 3.7 s, 14.0 s | 1.3 s, 16.8 s | 1.5 s, 3.9 s | 1.6 s, 3.5 s | 1.5 s, 3.4 s |

- **The training mostly teaches the model to express what it already understood.** Drafts go from 0 to 9 right, and not by form alone: at step 400 the airlines pay and the farmers
  receive, and Iceland's and Egypt's sides are right, in sentences unlike any in the training data. But asked without any form (is this statement right, or the same turned around?) the
  model hardly changes: 32 pairs untouched, 29, 33. Forty pairs are too few to see small differences. Nothing shows that it understands more than before.
- The untouched model mostly repeats the sentence as prose, which looks like understanding and is not. It contradicted itself on the airport farmers. With the
  form explained it fills every field and invents sums and years.
- Step 200, right: the change "1200, within 10 km", the actors, the house, the pardon. Worst: pays the rich for "Make the rich feel it"; lets farmers pay for
  their own noise money; pays lottery winners; pays the submarines; all three talks lose or swap a side.
- Its reasons ("why") are mostly nonsense: "Grandparents can care for their own children, and some employers want to hire them."
- Step 400, still wrong: swaps the wage tax for land as "untax wages, only land"; gives the submarines a duty. Partly: ignores "make it 1200" and keeps 900 **without a word**; loses "halved",
  the school gardens, "instead of the parents", that grades end, and that students study with *us*. "Make the rich feel it" is now taken as a wish, but the three ideas offered are about pensions.
- **Step 600 is not better than step 400**, although the loss fell from 0.52 to 0.27: the second pass learns the examples, not the skill. New right: the hedge, the honey, 1200. Newly wrong: patients are paid to
  read to actors, the state pays the companies for their e-mails (both right at 400), the airlines drop out of the changed law, submarines become "a boat for every homeless person".
- On dev examples of the known kind (`results/dev-200.txt`) it fills laws to 0.70 and changes to 0.82 by field. That flatters it: unusual ideas do far worse.

## 2. The engine, tested with right answers and no model

`trace.gd … given` feeds hand-written right answers in. What comes out is the engine's fault alone.

| Law (Germany) | Result | Cause |
|---|---|---|
| No wage tax, tax land instead | costs $461bn (9% of GDP), growth +2.3, approval +8, 98% to pass | Wages are "30% of GDP" everywhere, a full cut is capped at an arbitrary 30%. The tax raises 4.8% of GDP ($245bn), so more is lost than exists. "Over ten years" ends the law instead of phasing it in. The land tax gets an assumed 10%. |
| Half the water bill for a hedge | $7.7bn for 1% of the people | The cost of a tax cut ignores who gets it |
| Lottery winners spend a tenth locally | freedom −0.9 nationally, $205m for the state | A floor for "principles" ignores that a handful are touched; every rule costs 0.004% of GDP |
| Grades become letters | $205m, 95% | the same |
| Pardon for the museum thieves | stability −2.9 | the same floor |
| Hives on ministry roofs, no reading given | inflation −1.7, growth +0.85, approval +6, stability +3.8 | "Allow" is half the ban of the whole subject (farming), turned around |
| Levy on evening e-mails | raises $233m, shown as if known | Number of e-mails comes from the size word "tiny"; not marked as a guess |
| Actors read in hospitals | $2.6bn, 100,000 actors full time | Size word "rare"; an hourly wage always means 1,700 hours a year |
| Talks with a term the engine has no verb for | silence | The line is dropped without a word: a dead end, or worse, a deal without the half that the player offered (Mongolia, step 400) |
| Levy on evening e-mails, read correctly by the model at step 400 | costs $129bn, raises $168bn, 97% to pass | "The money" has no sum, so every worker gets 6% of an income; "50 cents" without "each" is not understood as a price per e-mail, and a tax of 10% on all companies is assumed |

Root causes, in order of weight:
1. **Quantities do not come from the country.** `society.json` has one share per group and one market per subject for all countries, and the model picks size words.
   Farmers: 6% of every population; by the data about 0.5% in Germany and 16% in Nigeria. Alcohol: 1.5% of GDP everywhere; the data say 0.75% and 0.24%.
2. **Effects do not follow from a mechanism.** `SimMade.effects` turns words ("better: honesty", "strongly") into points. Reach counts by its fourth root,
   so 0.005% of the people still give 8% of the full effect.
3. **One number for four questions.** `chance()` mixes popularity, principle and missing money, and is always 76–98%. Nobody asks whether the sum exists, or
   what lenders will say. Prepared decisions share the last part: `Sim.passing(dispute)`.
4. **Nothing is held against what exists**: no law is checked against the tax it cuts or the budget line it uses, though `SimBudget.ledger` knows them.
5. **Groups overlap unnoticed.** Two measures for "students" and "young people" count the same people twice.

## 3. Data that can be had (checked on 1 January 2027, countries out of 196)

| What | Source | Countries |
|---|---|---|
| People by age and sex in five-year groups, births, deaths | World Bank / UN | 195 |
| At work, self-employed, farm / industry / services, jobless, jobless youth | World Bank (ILO estimates) | 179 |
| Household spending on food, meat, alcohol, tobacco, clothes, vehicles, transport, communication, restaurants, housing and energy, recreation | ICP 2021, World Bank source 90 | 162–165 |
| Value added of farming, industry, manufacturing, services; oil, gas, coal, mineral, forest rents | World Bank | 184–194 |
| Health and education spending, pupils, teachers, nurses, soldiers | World Bank | 174–194 |
| Income of the richest and poorest tenth or fifth | World Bank | 171, often old |
| Already in the game: budget lines and taxes, city share, residents born abroad, extreme poverty, credit, tourism | `countries.json`, `circumstances.json` | 137–195 |

Not found at a host this environment reaches: jobs by occupation (ILO), tenants and owners, disability, household types. Small states lack ICP and jobs data.

## 4. Proposed architecture (NOT started; waits for the owner's word)

**The model says what something is. The engine says how much of it there is and what follows. The main simulation moves the country.**

1. **Accounts** (`sim/accounts.gd`, data from `tools/data`, read-only for both sessions): people, household spending, branches, budget and taxes of each country.
   Every value has a source, a year and a quality: measured, estimated from similar countries, or assumed. They move with the game: people age, migrate, lose
   work; spending and branches follow GDP and income; budget lines are those of `SimBudget`.
2. **Descriptions instead of lists.** The model describes what the player named: what kind of thing (people, goods, activity, place, institution), what it is part
   of, and what narrows it ("has work", "over 60", "rents", "near an airport"). It gives no size. Nothing has to be predefined; only the accounts are.
3. **Counting without double counting.** People are a table of cells (age × sex × work × income × city or country), fitted to the country's totals. A group is a
   set of cells. "Working pensioners", "students or under 25", "all but farmers" are set operations, so overlaps count once. A parent in the accounts is
   a hard upper limit for any part.
4. **What no data covers** ("plants a hedge"): a range, not a number. Upper limit: the smallest measurable set it is part of (people with a house). Who takes part follows
   from what it pays against what it costs them. The page shows the range and lets the player set a limit to the money. **The true number shows once the law
   runs**, and can become an event: twice as many applied as planned.
5. **Mechanisms with units**, few and general: move money, buy work or goods, change a price, forbid, oblige, permit, change an owner, inform. Each acts on accounts:
   a price change works through the size of the market, how buyers react and how much is passed on; a ban through the activity, compliance and what
   replaces it. They hand the main engine what prepared decisions hand it, sized by money, people reached and carrying out. No points for words, no floor. A
   law for forty people changes forty lives and no national figure, but can still be news.
6. **Four answers, kept apart:** *possible* (do the sum, the workers and the legal power exist), *affordable over time* (debt path and lenders, `SimBudget`), *liked* (what each group gains
   and loses as far as they notice it now), *passes* (party by party: what their voters get, coalition, deals, decree). Later costs are noticed late, so a ruinous law can be
   popular and pass, and hurt afterwards.
7. **One simulation.** `made.gd` shrinks to a translator from a law to mechanisms. Votes, budget, lenders, effects over time belong to the simulation session
   (it plans bills with stages in `sim.s.bills`). `SimMade.chance`, `effects`, `AREAS`, `REACH`, `TRADE` and the shares in `society.json` go.

Worked through with real figures: abolishing the wage tax costs at most the 4.8% of GDP it raises in Germany ($245bn) and 1.25% in Nigeria. It is possible, not affordable without
the land tax, popular at first, and its vote depends on the parties. 900 dollars a year for everyone who works on a farm (not only near airports) reaches about 440,000 people in Germany ($0.4bn) and
about 38 million in Nigeria ($34bn, 12% of GDP, more than all the state's revenue: not possible).

**Together with the simulation session.** Its audit (`docs/simulation-audit.md` on `claude/funny-darwin-ttd27g`) finds the same core fault in the prepared decisions: they pay out
points instead of changing a condition. Its proposal is one chain, instrument in force → condition → figure → people and politics. The two proposals fit:
- A player's law becomes an **instrument like any other**: kind (law, value, programme, building, one-off), condition it works on, amount, people reached. It uses their list of instruments, their
  conditions, their bills and votes (`stand`). Ours ends at the translation and the counting of people and money.
- So mechanisms (5) feed their conditions, and `SimMade` gets no effect numbers of its own. A player's law on the same matter as a running instrument joins it and does not stack.
- Tax bases are added once, in the budget module.
- **Neither proposal is approved. Order:** owner decides on both → shared table → their trial slice (health, safety, integration) → player-written laws on those three subjects → the rest.

Proposed shared table, one row per country and measure: `country, measure, value, unit, year, source, kind (measured | modelled by the publisher)`. Measures: people by sex and age (five-year groups), births, deaths,
in work, self-employed, farm / industry / services, jobless, jobless youth, city share, born abroad, income of the top and bottom tenth, household spending by 12 kinds, value added by 4 branches, rents of oil, gas, coal, minerals,
pupils, teachers, nurses, soldiers, and the budget lines already in `countries.json`. **Unknown stays unknown in the table.** Where a law needs a missing value, the estimate is made when asked, as a range,
marked as an estimate, and never written back.

**Limits, plainly**
- It cannot know the number of beekeepers or evening e-mails. It gives an honest range, sometimes a wide one.
- The table of cells is fitted from totals. How traits go together (old and poor and rural) is partly assumed, and wrong somewhere.
- How people react to prices is known for broad goods in richer countries. Elsewhere it is a stated assumption, with a wider range.
- Parties have names and seats but no positions in the data. Until such data is found, the vote rests on their voters' gains, government or opposition, and deals.
- Cultural and moral effects (freedom, honour, trust) have no unit. They stay a judgement, limited by how many are touched and shown as such.
- Evidence for the size of effects is thin. The simulation session grades it (A to D, its F17); a law by a player is mostly C or D and says so.
- Everything still hangs on the model reading the sentence right. Today it mostly does not.

Order of work: accounts and counting with tests against published figures → mechanisms for money and prices → possible/affordable → vote and opinion together with the simulation session →
bans and duties → delete the old tables.

## 5. Open
- Results at steps 400, 600, 800 and the end, each against the untouched model.
- The training set teaches sizes (1,112 of 3,614 rows, `place`) and "reach". Under section 4 the model must no longer say these. The next training needs new targets.
- Ideas to raise understanding, to be tested, not assumed: pairs of sentences that differ only in who gives and who gets; letting the model check its own draft with yes/no questions (the untouched
  model tells 32 of 40 pairs apart); describing first, then filling fields.
