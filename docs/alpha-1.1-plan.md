# Alpha 1.1: overhaul plan

Written after an audit of Alpha 1.0 and the owner's own play. It replaces earlier decisions where they conflict.

**State on 1 January 2027:** the audit is done. Two sessions work on the rest: one on the AI (section 5), one on everything else, which has begun with the map (section 6). Alpha 1.1 is not to be released before all of it is done.

**Change of direction, 1 January 2027, by the owner:** the AI is part of the simulation engine, not a feature beside it. There is no chatbot and no advisor page; questions and analysis stay in Insights. The AI makes things possible that cannot be prepared: laws in the player's own words, real negotiation with governments, dealing with parties and ministers, own answers to events. The simulation keeps deciding what is possible and what follows. The interfaces for both sessions are in [ai-interface.md](ai-interface.md).

## The one-sentence diagnosis

The game knows a lot about 196 countries and then ignores almost all of it: the data differs, the rules that act on it do not.

## What the audit measured

| Finding | Evidence |
|---|---|
| A policy does the same thing everywhere | Income tax up by 1% of GDP costs 3.1 points of approval after two years in Germany, Sweden, Nigeria, China, Somalia and Haiti alike. Growth differs by 0.04 points. |
| The country forgets | A 10-point shock to approval, growth or inflation is about 90% gone after 12 months. Each figure is pulled back to its 2026 value. |
| Events do not follow the world | 146 events are drawn from a weighted deck. 9 of them become likelier as a problem gets worse. |
| Organisations are labels | 19 blocs affect relations; a few add a defence promise or an event. There are no duties, votes, joining or leaving. France can sign a trade deal with Germany. |
| Relations come mostly from UN votes | The US starts "Cool" with Jordan, Saudi Arabia and Morocco and "Strained" with Egypt. |
| An election is one dice roll | It reads approval in one month. Doing nothing, then four months of giveaways, won 75% of elections in 72 countries; doing nothing won 24%. |
| The AI matches words, it does not understand | 11 of 30 ordinary orders came back as something else, 6 of them with no sign of doubt. |
| Map names go missing | 46 of 128 countries clearly visible on screen had no name, in 14 test views. Each has one fixed anchor point; if that is off screen or under a panel, the name is dropped. Canada and China were unnamed at 11% of the window. |
| The map has no levels of detail | About 1.08 million triangles are drawn for every moving frame. The whole world is one mesh, so nothing out of sight is skipped. |

The data needed to fix the first row is already in the repository: 15 budget and society levels for all 196 countries and 28 living conditions, most of them for 165 countries or more. The first are only shown to the player. The second choose which needs and events appear. Neither changes the size of a decision's effect.

## Redesign, patch, keep

| Redesign | Patch | Keep |
|---|---|---|
| Economy and how decisions take effect | Map names and levels of detail | Look, interface components, globe |
| Approval, parties, elections | Pages that are rebuilt on every click | Data pipeline with sources and dates |
| Events | Save format (new version) | "Every change has a named cause" |
| Diplomacy, organisations, war | | Trying decisions in a copy of the country |
| The AI, now part of the rules of play | | Same seed and decisions, same game |
| The monthly rhythm and first hour | | |

To be deleted: approval as a stored number, the pull back to 2026 values, and the invented opposition leader and ministers wherever real ones are on record.

## 1. Economy: effects are worked out, not written down

**Now:** each decision carries fixed numbers, such as "approval -2.6", applied to everyone.

**New:** a decision changes an instrument (a tax, a budget, a rule). The effect is worked out from the country:

`effect = size × who is exposed × how well the state can carry it out × the state of the economy, over time`

- **Exposure** from existing data. Pensions matter more where many people are old. Food prices matter more where people are poor. Income tax reaches few people where most work is informal.
- **State capacity** from corruption, tax take and stability. Weak states lose part of what they spend, and take longer.
- **Things that build up:** infrastructure, skills, state capacity, debt, trust. They change slowly and do not spring back. A neglected school system shows after years, and so does a good one.
- **Short-term movement** (demand, prices, jobs) still settles, but toward what the country has become, not toward January 2026.
- **Money is real:** a budget in the country's currency, with income, spending and borrowing. Lenders react gradually through interest rates instead of a hard stop.
- **Sizes come from research** where there is a usable range, such as how much growth a spending cut costs. Each has a note on its source. Where there is none, it is listed as our judgement.

**Done when:** the same decision has visibly different results in six contrasting countries for reasons the game can explain, and ten untouched years in all 196 countries stay within the range seen in real data for 2000 to 2024. This checks that behaviour is plausible. It does not make the game a forecast.

## 2. Politics: voters, parties and institutions

- **Voter groups** instead of one approval number: about eight, such as pensioners, low earners, business owners, rural people and public employees. Their size comes from each country's data. Approval becomes the sum of their views.
- **Voters remember and expect.** They judge direction over the term, discount gifts just before a vote, and hold on to broken promises. This removes the bribe strategy at its root.
- **Parties have positions** and compete for groups. Coalition partners want things and can leave.
- **Real electoral systems:** proportional with a threshold, constituency majority, two-round president, electoral college. One-party states, monarchies and juntas get a different contest: keeping the army, the party, the clergy or the family on side.
- **Laws take time:** propose, negotiate, vote, carry out. An agenda of a few serious things replaces three clicks a month.

### Real people

Coverage found in Wikidata, without any manual work:

| At the start of 2026 | Countries |
|---|---|
| Head of state and government | 196 (already in the game) |
| Leader's own party | 179 |
| At least one party with a current leader | 165, and 127 with three or more |
| At least three parties with an ideology on record | 168 |
| Foreign minister | 141 |
| Seats in parliament | 155 (already in the game) |

South Africa, the Philippines, Bangladesh, Iraq, Iran and China are among the 41 without parliament data and need manual work. Other ministers were not measured: the service limited our requests.

Rules, because these are real living people:

1. Real names, offices, parties and published positions at the start. Every entry has a source and a date.
2. The game never puts invented quotes in their mouths and never invents crimes, scandals, illness or death for them.
3. What they do in the simulation is described as an office acting ("The opposition rejects the budget"), and is clearly simulated.
4. People who enter office later in the game are invented and marked so. Gaps are shown as an office, not filled with a fake name.

## 3. Events become situations

A situation is something going on, with a cause, people involved, a stage and a way to grow or end. The simulation creates it; no deck is shuffled.

Example: food prices rise, in a poor and mostly urban country, and the government has just cut subsidies. Protests start in the cities, unions join, the army is asked to step in, and a neighbour closes its border. Each step has a reason, and each can be headed off.

- About 30 kinds of situation at first (unrest, bank trouble, drought, separatism, coalition crisis, border standoff, refugee flow, strike, corruption case without real names, and so on). Each combines with local causes, so they play out differently by country.
- Two to four run at a time. News, requests, the map and Insights all speak about the same ones.
- A situation can be answered in the player's own words, and laws the player wrote can cause one (see [ai-interface.md](ai-interface.md), part 4).
- Dated real events of 2026 stay, as starting points.
- The best of the 146 existing texts are reused as steps inside situations.

## 4. Diplomacy, organisations and war

- **Treaties and memberships are objects with duties, benefits and a way out.** The EU holds trade and tariffs for its members, the euro removes interest rates, NATO members answer an attack. This also makes joining, leaving and breaking rules possible.
- **Organisations decide:** first the EU, NATO, the UN Security Council and General Assembly, the African Union, ASEAN, OPEC, and the IMF as lender. The others keep a simpler form.
- **Relations** start from treaties, alliances, arms supply, aid, trade and known disputes. UN votes become a minor part. The hundred or so most important pairs are checked by hand.
- **Governments want things** and bargain over several issues at once. The talks themselves are built by the AI session; what a government wants and what a treaty or union allows comes from here (see [ai-interface.md](ai-interface.md), part 2).
- **War** has aims, reach, supplies, losses and supporters. Wars that were under way start with the land that is really occupied. Peace needs terms both sides can live with, so one click no longer ends the war in Ukraine. Nuclear weapons deter, and threats carry real risk.
- War stays at the level of a head of government: aims, resources, limits, allies. No moving of units.

## 5. AI: part of the engine, not a chatbot

**What it is for.** Until now the player chooses, and a text is only another way to choose. With the AI the player can write what nobody prepared:

- **Laws of their own.** "Give every student 200 euros a month, paid by a tax on luxury cars, until 2028." The model puts this into terms. The simulation works out the cost, says what the tax can raise and what is missing, who is for and against, and puts it to the vote. The law stays in force, can be changed in words, and has consequences later.
- **Negotiation.** Put an agreement together with a government in a few rounds. It weighs every term by its own interests, says what bothers it, makes a counter-offer, believes an argument only if it is true, and loses patience. Governments also make offers of their own.
- **Politics at home.** The same kind of talk with a party or a minister who has something to give.
- **Events.** An answer of your own counts by how far it settles the matter. Laws the player wrote become causes of new situations.

**What it is not.** It is not a chat window, not a second Insights, and not a better way to pick from a list. It appears in New Decision, on a country's page, with parties and ministers, and in situations. It gets no page that replaces nothing.

**How the work is divided.** The model understands. The simulation validates, calculates and decides. They share one format, called terms. The format, the functions and the files each session owns are in [ai-interface.md](ai-interface.md).

**Fixed by the owner**

- The model is Qwen3.5 0.8B at 4 bit (532 MB), on the processor alone. No graphics card is assumed.
- The whole game, with the model running, stays below 2 GB of memory, and aims for 1.5 GB.
- A few seconds for a good answer are fine. The game stays usable meanwhile.
- Nothing wrong is ever presented with confidence. When something is unclear or missing, the game asks.
- Gameplay comes before test scores.

**What the model can and cannot do, measured**

| Task | Result |
|---|---|
| Judge which prepared decision an order means, two lists not used for tuning (90) | 75 right, 6 wrong without asking. Rules alone: 65 and 16 |
| Write an explanation from given facts | 3 of 8 right at 4 bit, 5 to 6 of 10 at full precision, 6 of 10 with a model of twice the size |
| Understand a follow-up from what was said before, untrained | about 11 of 20 at 4 bit, 7 of 10 at full precision, 8 of 10 with a model of twice the size |
| Memory of the exported game while it thinks, highest | 1,237 MB, without it 526 MB |
| Time per order, half within | 2 s on two threads |

These are small samples, graded by hand. The conclusion: the main fault was asking it to work out and phrase an answer at once. The 4 bit version costs a little. So the model does not write facts, and it is trained for the narrow tasks it has. The training adds about 7 MB to the 532 MB and runs on a processor (`tools/mind`).

Memory was measured on Linux, with the picture drawn by the processor. Windows, macOS and a real low-end computer have not been tested.

**Training and how it is judged**

- A first training run, on prepared decisions and advisor talk, was stopped after 7% because its aim had changed. Nothing of it is used: training starts again from the published model with the examples below.
- The new examples are about laws with amounts, sources of money, conditions of eligibility and limits in time, about negotiation, treaties and counter-offers, about parties and ministers, about unusual answers to events, and about what is on the table at that moment. Choosing prepared decisions becomes a small part, advisor talk goes.
- Whole subjects, groups and combinations are kept out of training. Only results on those, and on sentences written by hand before training, count as understanding.
- The main measure is play: of ideas the old game had no decision for, how many become a working law or agreement with the right terms, how many lead to a fitting question, and how many come out wrong without a question.

**State of the work**

- Done: `app/mind.gd` runs llama.cpp as a separate program, started when needed and ended after 90 seconds without use, on a thread against a copy of the game. The list of groups and subjects (`data/content/society.json`), a first version.
- Running: the new training examples and the hand-written tests for them.
- Next: `sim/made.gd` and `sim/pact.gd` with their tests, then training, the pages, then parties and ministers, and events.
- Then: programs for Windows and macOS, the download of the model, licences and release files.

## 6. Map and performance

- Names are placed in the visible part of a country, and countries larger than a set share of the window always get one.
- Three levels of detail, split into regions, so that distant and hidden parts cost little.
- Pages update what changed instead of being rebuilt.
- The map shows situations: unrest, occupied land, drought, closed borders, projects.
- **Targets:** 60 frames a second at 1440p on ordinary built-in graphics, no visible pause on a click. Measured on real machines: the test computer here has no graphics card and cannot show this.

## 7. The player's experience

- **Start:** name of the game, what you are trying to do, and a first month that teaches by playing.
- **Time:** "Continue" runs until something needs you. Quiet months pass by themselves.
- **Front page:** the two or three things that matter now, in words, with a reason and a face or place. Figures one tap deeper.
- **Consequences come back:** "You closed the mines in 2027" is part of the story in 2029.
- **Goals people understand:** win the vote, hold the coalition, keep the promise, leave something behind.
- **The rule against spreadsheets:** depth in causes, not in controls. A new system must appear in an existing place, and may add no new page without replacing one.

## All 196 countries

The advice to make five countries excellent and leave the rest basic is withdrawn. With effects worked out from data, every country differs without writing content for it. Six contrasting countries (Germany, the United States, India, Nigeria, Saudi Arabia, Ukraine) serve as test cases for the shared engine, not as favourites.

Honest limit: small states with little published data will stay less distinct, and the game will say what it estimated.

## Order of work

Each stage ends with a build to play. If it is not better to play, the next stage waits.

| Stage | Contents | Playable result |
|---|---|---|
| 0 | Map names, levels of detail | The same game, smoother |
| 1 | New economy with worked-out effects, lasting change, new budget | The same decision feels different in Nigeria and Sweden |
| 2 | Voter groups, parties, electoral systems, real people, laws that take time | An election you have to earn |
| 3 | Laws in your own words and negotiation (started early, in a session of its own) | You can write a law nobody prepared, and bargain with a government |
| 4 | Situations, new rhythm, new front page and first month | A term with a story |
| 5 | Treaties, organisations, relations, war | A world that pushes back |
| 6 | Play, tuning, and testing on Windows, macOS and weak graphics | Alpha 1.1 |

If this proves too much for one release, stage 5 is cut first: EU, NATO and the war fixes stay, and the other organisations move to 1.2.

## How we will know it is good

- People play it. Program tests guard against breakage and no longer count as proof of quality.
- Bots are written to cheat: bribing, spamming, copying one plan everywhere. A cheat that works is a bug.
- Written orders are measured on sentences from real players, not on ours.

## What this will not be

A forecast, a complete model of any country, a tactical war game, or an AI that is never wrong. Saves from Alpha 1.0 will not open in 1.1.
