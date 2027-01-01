# The AI as part of the simulation: interfaces

For both sessions working on Alpha 1.1. It says what the AI is for, how words become gameplay, and which side owns what.
Status marks: **ready** is in the code, **agreed** is the shape to build against.
This is today’s code. The size words and effect words in it are to go (see `custom-laws-audit.md`, section 3; waits for the owner).

## What the AI is for

The AI is not a chatbot, and it gets no page of its own. Questions, figures and analysis stay in **Insights**.
It lets a player do things nobody has written down beforehand, in the places where they already play:

| Where | What becomes possible | Not this |
|---|---|---|
| New Decision | Write a law in your own words, with an amount, a group, a way to pay, a period and conditions. Change it in words until it is right. | Picking from a list |
| A country's page | Put an agreement together with its government, hear objections, get a counter-offer, argue, give way, sign or leave | One button with a chance of success |
| Parties and ministers | Win a party or minister over with something they want, in your words | A fixed price |
| A situation or event | Answer it with a law or an offer of your own | Three prepared answers |

And the world writes back: a law you wrote is remembered, costs what it costs, wins and loses people, and comes back as a situation later. Governments put agreements of their own on your desk.

## Who does what

```
what the player writes
   → the language model puts it into terms         app/study.gd   what is meant, what follows from it, what is missing
   → the terms are checked and matched to the game  app/terms.gd   hard facts have to come from the player, the rest has to make sense
   → the player sees the reading and corrects it    app/bill.gd, app/talks.gd
   → the rules validate, calculate, accept, refuse  sim/   money, effects, votes, what a government wants
   → sentences made from that result                sim/, app/
```

1. **The model understands and infers, the rules decide.** It may conclude that a tax on yachts hits the rich, that leaf blowers are about noise, or that returning stolen art is hard to give. It never decides what that leads to in this country.
   - **Hard facts** (sums, dates, names) have to come from the player, the draft or the situation. A number worked out from them ("twice that") is kept and marked for the player to check.
   - **Inferences** are checked for sense, not for matching words: the kind has to exist, nobody gains and loses by the same thing, and who is paid does not count among the losers. The page shows them as a reading, and the player can strike out each one before deciding.
2. **The simulation only sees terms,** never text to interpret. The same terms and the same seed give the same game. Saves keep the terms and the player's words, not the model's state.
3. **A gap is a question.** If it is open who or what is meant, the player is asked. An open sum is filled with an estimate that is called one, with buttons to halve or double it.
4. **Without the model** the game is playable: prepared decisions stay, and terms can be chosen by hand.

Limits to design for: the model has 0.8 billion parameters. It can put a sentence into terms, keep track of a table of terms over a few rounds, and answer a narrow yes or no. It got facts wrong when it wrote freely, so leaders' answers are built from the reasons the simulation returns.

## Terms

The one format both sides share. Plain dictionaries that survive JSON.

```gdscript
{
  "do": "pay",                 # what is done, one of the lists below
  "what": "",                  # a subject from content["society"]["things"], or ""
  "who": "students",           # a group from content["society"]["groups"], or ""
  "sum": 2400.0,               # dollars a year: per head if "each", otherwise in total. 0 if no amount was named
  "each": true,
  "size": 1.0,                 # where there is no sum: 0.5 a little, 1 normal, 1.5 a lot
  "months": 0,                 # how long. 0 is until further notice
  "fund": {"by": "tax", "what": "luxury"},   # tax, cut, debt, or {} if nothing was said
  "about": "",                 # what it is about, in the player's words, if the subject is only what it belongs to
  "rate": 0.05,                # a share, where one was named. Optional
  "part": true,                # only some of the group or subject ("only", "except"). Optional
  "heads": 0.002,              # share of the population, where the group is not in society.json. Optional
  "market": "small",           # how much of it is sold, where the subject is not in society.json: huge, large, medium, small, tiny, none. Optional
  "sense": {"why": "", "reach": "some", "felt": "strongly", "better": ["health"], "worse": [], "for": ["nurses"], "against": ["rich"]},   # laws
  "stake": {"give": "serious", "get": "light", "why": ""},   # agreements, for terms with no price of their own
  "said": "200 euros a month for every student"   # the player's words, for showing
}
```

| Used in | `do` |
|---|---|
| Laws | `pay`, `spend`, `save`, `tax`, `untax`, `ban`, `allow`, `require`, `cap`, `own` (take into public hands), `sell` |
| Answers of the day | `talk`, `force` (send someone by order), `speak` (in public), `probe` (an inquiry), `wait` |
| Agreements | `money`, `loan`, `forgive` (debt), `trade` (lower tariffs), `supply` (energy, food, goods), `arms`, `troops`, `leave` (withdraw troops), `protect`, `unsanction`, `visas`, `research`, `prisoners`, `backing` (diplomatic), `reform` (in the other country), `end` (stop doing something), `peace` |

`sense` says which way things go, never how far. `reach` is all, half, many, some, few, rare or handful. `better` and `worse` name areas of life (`SimMade.AREAS`): incomes, jobs, prices, business, health, education, housing, safety, order, freedom, fairness, honesty, environment, defence, community, supply. Each area has its figures, its problem in `needs.json` and its channel in `impact.json`. So a law nobody foresaw goes through the same sizes as a prepared one.
A date or a figure to wait for is not part of an act. The whole law becomes a standing instruction (`SimOrders`).

`game/data/content/society.json` (**ready**) lists the groups and subjects: names, the words people use, the share of the population, what can be taxed, what spending or a ban does, and the problem in `needs.json` a subject belongs to. Its sizes are this game's judgement and a first version. **The economy overhaul may replace every number in it.** Ids and words are what the AI side depends on. New entries can be added at any time and need no training.

## 1. Custom policies: `sim/made.gd`, class `SimMade` (ready)

| Function | Returns |
|---|---|
| `check(sim, acts) -> Dictionary` | `{"gaps": [{"act", "field", "why"}], "barred": ""}`: what has to be asked, or why it cannot be done here |
| `cost(sim, acts) -> Dictionary` | `{"out", "in"}` in % of GDP a year, `"short"`: what the named source cannot raise, and `"assumed"`: whether a sum is an estimate |
| `effects(sim, acts) -> Array` | the usual effect list (`{"m", "shift", "for", "lag"}`) for `SimEffects` |
| `sides(sim, acts) -> Dictionary` | `{"for": [...], "against": [...]}`: group names with a weight |
| `chance(sim, acts) -> float` | of passing |

In the plan of the month it is `{"kind": "made", "id", "title", "acts", "words", "label"}`. Laws in force are in `s["made"]` as `{"id", "title", "acts", "since", "until", "words"}`.

Changing a law is a new one with `"of": id`. Ending it is `{"way": "end", "id", ...}`. `step`, `echoes` and `amend` let laws run out, come back to the desk and be changed there. Random numbers are their own (`own_dice`), so nothing else in a game shifts.

**With the new economy:** sizes go through `SimImpact.fit`, and demand comes from the budget alone. **For voter groups:** replace `sides`. The signatures stay, so the page and the model do not notice.

## 2. Interactive diplomacy: `sim/pact.gd`, class `SimPact` (ready)

A table is `{"with": "KEN", "give": [acts], "get": [acts], "months": 0}`, always seen from the player.

| Function | Returns |
|---|---|
| `check(sim, table) -> Dictionary` | as above: gaps, or why it is impossible (no energy to sell, not at war, a union decides on tariffs) |
| `worth(sim, id, act, receives) -> Dictionary` | `{"v": points, "why": sentence}`: what one term is worth to a government |
| `weigh(sim, table) -> Dictionary` | `{"total", "parts", "mood"}`. 0 or more is acceptable to them |
| `wishes(sim, id) -> Array` | acts this government would like, most wanted first |
| `reply(sim, id, move) -> Dictionary` | `{"say", "agreed", "over", "asked"}`: their answer with its reason, and the changed table they would sign (`asked`). What they ask for, they accept |
| `talk(sim, id)`, `closed(sim, id)` | the talks going on (`s["talks"]`), and why they cannot go on |
| `proposal(sim) -> Dictionary` | an agreement another government wants, for the desk |
| `effects(sim, table) -> Array` | the usual effect list |
| `sign`, `step`, `break_off` | keep `s["pacts"]`, let them run out, be broken and be remembered |

A `move` is `{"kind": "propose" / "accept" / "refuse" / "argue" / "threaten" / "ask" / "leave", "argument": "", "table": {...}}`. Arguments are `threat` (a shared enemy), `past` (earlier help), `gain`, `ties`, `need`. The model names the argument, and the simulation checks whether it is true before it counts.

**For treaties, organisations and real interests:** `worth`, `wishes` and `check` are the places to connect. What a union or alliance decides for its members belongs in `check`. If treaties become objects of their own, `sign` should create them, and `s["pacts"]` can go.

In the plan of the month it is `{"kind": "pact", "id", "table", "title", "label", "words"}`.

## 3. Political interactions (agreed, next)

The same table, with another side: `"with": "party:3"` or `"with": "minister:economy"`. They give `vote` (support for a law in the plan), `join` (the coalition) or `stay` (in office), and want laws, posts or money for something.
What a party or minister wants comes from `SimPact.wishes` and `SimPact.worth`. **For real parties and leaders:** these two need a party's positions and groups. Until then they use what exists: seats, popularity, `SimCabinet.lean`, loyalty.
A real person never gets an invented quote. Answers are written as the act of an office or a government, as section 2 of the plan requires.

## 4. Dynamic events (ready for the desk, agreed for situations)

**From the AI side to situations**

- A law in `s["made"]` can be a cause. `SimMade.echoes(sim) -> Array` returns what could come of laws in force: `{"id", "title", "law", "who", "why", "weight"}`, such as a group that wants more, costs above plan, or a source of money that dries up. Until situations exist, these go to the desk as ordinary events.
- A government's own proposal is a desk item with a `table` in its `vars`. It can be accepted, declined or talked about.

**From situations to the AI side.** Whatever replaces the desk, a situation or event that can be answered freely needs:

```gdscript
{"uid", "title", "text", "topic", "options": [{"label": ...}],   # as now
 "who": "farmers", "what": "fuel",      # ids from society.json, if it has them
 "with": "KEN",                          # the other side, if there is one to talk to
 "asks": [acts]}                         # what would settle it, if that can be said in terms
```

How far an answer settles it is `SimMade.settles(sim, acts, who, what) -> {"settles": 0..1, "why"}`. Until events carry `who` and `what`, they are looked up in the title and text. `SimMade.aftermath` turns the rest into a part of what happens if nobody answers. A plan entry carries `"event": uid`.

## Who owns which files

| AI session, branch `claude/serene-bardeen-mcsj7w` | Overhaul session, branch `claude/funny-darwin-ttd27g` |
|---|---|
| `app/mind.gd`, `app/reader.gd`, `app/draft.gd`, `app/terms.gd`, `app/study.gd`, `app/bill.gd`, `app/talks.gd` | `ui/`, the map, other pages |
| `sim/made.gd`, `sim/pact.gd`, `data/content/society.json`, `data/content/events_made.json` | every other file in `sim/` and `data/` |
| `tools/mind/`, `tools/memory.sh`, `tests/spoken.*`, `tests/memory_player.gd`, `tests/ideas.*`, `tests/suites/terms.gd` | everything else in `tests/` and `tools/` |

- **Shared places.** The AI session adds a few lines to these files and no more, each marked `# player-written`: `sim/sim.gd` (`why_not`, `_resolve`, one call in `end_month`), `sim/memory.gd` (`effects_of`, `_cause`, `_area`), `sim/reason.gd` (`chance_of`), `sim/content.gd` (loads two files), `sim/effects.gd` (`law`, `pact`), `sim/text.gd` (`{law}`, `{group}`, `{terms}`), `app/panels.gd` and `app/main.gd` (one way in from a country's page). If those functions move, please carry the marked lines along.
- **What the AI side uses from the simulation:** `Sim.why_not`, `choose`, `passing`, `rel`, `trade_share`, `has_link`, `snapshot`, `restore`, `SimEffects.estimate` and `apply`, `SimMinds.troubles` and `shared_threat`, `SimMemory.trust` and `tie`, `SimNeeds.survey`, `SimEconomy.unaffordable`, `SimImpact.fit`. Please name it in the commit message when one of them changes.
- **Contract test.** `tests/suites/terms.gd` tries every kind of act on every subject in five countries, without the model. If it fails after a change to the simulation, the message says which promise above is broken.
- Neither session pushes to the other's branch. They meet through a merge into `main`, which the owner decides on.
- `app/advisor.gd`, `app/answers.gd` and `app/sources.gd` stay as they are and belong to Insights and existing questions.
