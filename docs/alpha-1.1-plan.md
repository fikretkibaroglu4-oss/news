# Alpha 1.1: overhaul plan

Written after an audit of Alpha 1.0 and the owner's own play. It replaces earlier decisions where they conflict.

**State on 1 January 2027:** the audit is done. Of the work itself, only the AI (section 5) has been started. Sections 1 to 4, 6 and 7 are untouched. Alpha 1.1 is not to be released before all of it is done.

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
| The AI that reads and answers | | Same seed and decisions, same game |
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
- Two to four run at a time. News, requests, the map and the advisor all speak about the same ones.
- Dated real events of 2026 stay, as starting points.
- The best of the 146 existing texts are reused as steps inside situations.

## 4. Diplomacy, organisations and war

- **Treaties and memberships are objects with duties, benefits and a way out.** The EU holds trade and tariffs for its members, the euro removes interest rates, NATO members answer an attack. This also makes joining, leaving and breaking rules possible.
- **Organisations decide:** first the EU, NATO, the UN Security Council and General Assembly, the African Union, ASEAN, OPEC, and the IMF as lender. The others keep a simpler form.
- **Relations** start from treaties, alliances, arms supply, aid, trade and known disputes. UN votes become a minor part. The hundred or so most important pairs are checked by hand.
- **Governments want things** and bargain over several issues at once.
- **War** has aims, reach, supplies, losses and supporters. Wars that were under way start with the land that is really occupied. Peace needs terms both sides can live with, so one click no longer ends the war in Ukraine. Nuclear weapons deter, and threats carry real risk.
- War stays at the level of a head of government: aims, resources, limits, allies. No moving of units.

## 5. AI: an advisor you can talk to, grounded in the simulation

**Fixed by the owner**

- The model is Qwen3.5 0.8B at 4 bit (532 MB), on the processor alone. No graphics card is assumed.
- The whole game, with the model running, stays below 2 GB of memory, and aims for 1.5 GB.
- A few seconds for a good answer are fine. The game stays usable meanwhile.
- It has to be a conversation: follow-up questions, discussing policies, explaining what one wants. Choosing better among set options is not enough.
- The aim is that no wrong decision is ever presented with confidence. When it is unsure, it asks.

**Built so far**

- `game/app/mind.gd` runs llama.cpp as a separate program, started when the page needs it and ended after 90 seconds without use. Reading and reasoning happen on a thread, against a copy of the game.
- The small network ranks what an order could mean, the model judges each of the first few with yes or no, and rules on direction are weighed in.
- `tools/memory.sh` exports the game, lets it play by itself and measures everything together. `game/tests/spoken.gd` measures the reading.

**Measured so far**

| | Without the model | With it |
|---|---|---|
| Orders read right, two lists not used for tuning (90) | 65 | 75 |
| Wrong without asking, the same 90 | 16 | 6 |
| Time per order, half within | under 0.1 s | 2 s on two threads |
| Right published figure for a question (24) | 22 | 21 |
| Right earlier decision recalled (12) | 8 | 7 |
| Memory of the exported game, highest | 526 MB | 1,237 MB |

Memory was measured on Linux, with the picture drawn by the processor. Windows, macOS and a real low-end computer have not been tested. For published figures and earlier decisions the model did not help, so the rules do that alone.

**Still open**

- The model wrote wrong explanations from right facts: it turned "little difference either way" into a no, and a shrinking deficit into a harm. Part of this is the wording of the game's own answers. Whether the rest is the model, the 4 bit version or the prompt is being measured.
- The conversation itself: what was said before, follow-ups, answers in its own words that are checked against the simulation's results before they are shown, and questions back to the player.
- The programs for Windows and macOS, the download of the model, licences and release files.

### The line between the AI and the simulation

The two are worked on at the same time, so each side keeps to its files.

| Conversation work | Everything else in this plan |
|---|---|
| `app/mind.gd`, `reader.gd`, `advisor.gd`, `answers.gd`, `sources.gd`, `draft.gd`, `tests/spoken.*`, `tests/memory_player.gd`, `tools/memory.sh` | `sim/`, `data/`, `ui/`, the map, and the other pages in `app/` |

- **The conversation will reach the simulation through one file,** `app/bridge.gd`, which is still to be written. It will offer: the decisions that are open with their titles, trying decisions in a copy, why something cannot be done, the causes of a figure, earlier decisions, and the state of the country. The model and the conversation will know nothing else about the simulation.
- **When the simulation changes,** only the bridge has to follow, and a test of its own will say what no longer fits. Until it exists, `reader.gd`, `advisor.gd` and `answers.gd` still call the simulation directly. The functions they use most are `Sim.why_not`, `Sim.snapshot`, `Sim.restore`, `SimReason.judge`, `SimReason.plan`, `SimMemory`, `SimNeeds` and `SimCouncil`. Please leave a note in the commit when one of them changes.
- **New kinds of decisions** (calling an election, leaving an organisation) become available to the conversation once they have a title and can be tried. The model does not have to be trained for them.
- **Without the model** the game stays fully playable.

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
| 3 | The conversation (started early, in a session of its own) | You can talk to your advisor |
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
