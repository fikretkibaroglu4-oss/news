# Alpha 1.1: state of the overhaul outside the AI

Work on branch `claude/funny-darwin-ttd27g`. The plan is [alpha-1.1-plan.md](alpha-1.1-plan.md). How words become gameplay is in `ai-interface.md` on the branch of the AI session. Nothing is released before all stages are done.

| Stage | State |
|---|---|
| 0 Map: names, levels of detail | Done |
| 1 Economy | Committed, but not good enough: see [simulation-audit.md](simulation-audit.md) |
| 2 Politics, voters, real people | Half built, waits for the audit |
| 4 Situations and rhythm | Open |
| 5 Treaties, organisations, war | Open |
| 6 Play, tuning, cheating bots | Open |

## What changed in the economy

- **Sizes are worked out for the country.** A decision is written down once, as it works in a typical country. `sim/impact.gd` gives it its size here, from who is exposed, how able the state is, and how the economy stands. `data/content/impact.json` holds the table, with a source or the note that it is our judgement. The page says why a decision weighs more or less here.
- **Things take time.** An effect can build up (`ramp`) or be felt less and less (`fades`). Schools and roads pay late and go on paying for years after the money stops (`via`).
- **No spring back to 2026.** The usual level of a figure follows what happens to it. A shock leaves something behind. Extremes that no country has kept up for ten years are drawn back.
- **Money.** `sim/budget.gd` keeps income, spending and interest. Lenders ask for more as the deficit and the debt grow, and firms and families pay it too. There is no wall. At 11 points above the usual rate, for more than three months, a state needs a rescue.
- **Budget decisions move demand,** more in a slump and less in an open economy.
- **Good and bad years** last for months. Ten years without any decision, in all 196 countries, are held against the real range of 2000 to 2024 (`tests/ranges.json`, made by `tools/data/ranges.py`).

Known gaps: Venezuela, Syria and Sudan still run outside the real range, because the last published figures already are. Unemployment moves less from year to year than in reality.

## For the AI side

- `SimImpact.fit(sim, effects, channel)` turns effects as written for a typical country into effects here. `channel` is an entry of `content["impact"]["channels"]`. `SimMade.effects` can use it.
- `SimEconomy.unaffordable` is now true only while a rescue runs. `SimEconomy.lending_limit` keeps its signature but is no longer a limit on decisions: it is the balance at which nobody lends. `SimBudget.risk(sim, id, balance)` gives the extra interest at another balance.
- `SimEffects.estimate` adds a row for demand (`"why": "demand"`).
- Saves have version 5. Games of Alpha 1.0 are refused with a plain sentence.
