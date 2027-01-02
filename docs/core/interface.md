# The door to the core

Everything outside `game/core` uses `Core` (`game/core/core.gd`) and plain data, nothing else. The core knows no language, no reading, no model. What a law can say stands in `game/core/data/acts.json` and can be read without the core.

```gdscript
var core := Core.new(); core.begin(seed)
core.command("KEN", {"do": "propose", "law": {
	"act": "give", "amount": {"value": 20, "unit": "dollars a month"},
	"who": {"age": [0, 5], "income_below": {"value": 3, "unit": "dollars a day"}},
	"only_if": [{"figure": "debt", "is": "below", "value": 90}], "title": "kept, never read"}})
core.step()                                        # one month, all countries
core.tryout("KEN", [[cmd, cmd], [cmd]], 48)        # two variants, four years, nothing changes in the game
core.figure("KEN", "child_deaths"); core.why("KEN", "child_deaths"); core.laws("KEN"); core.save(path); core.load_from(path)
```

| Call | Answer |
|---|---|
| `command(country, {"do": "propose", "law"})` | `{id, uncounted}`; `{id, same: true}` if it is already law; `{id, amends: true}` if only amounts are new; or `{unknown: [...], missing: [...]}` and **nothing has happened** |
| `command(country, {"do": "change", "id", "add" / "set": {"amount", "inspectors", "share"}, "end": months})` | `{id}` or `{unknown}` |
| `tryout(country, variants, months)` | for each variant `answers`; `open`: what came back unknown, missing or uncounted; `changed`: what differs most from doing nothing, each with its causes; `who`: each fifth in town and country, heads and percent more or less to live on |
| `figure(country, name)` | `{value, known, unit, start, year, better}`; `better` is 1 when more of it is good for people, -1 when less is, 0 when that is open; `value` null = nobody publishes it |
| `why(country, name)` | causes that add up exactly to the change since the start |

Rules that will not change: an identical law adds nothing; what the core does not know comes back by name; `uncounted` is kept and not carried out until somebody gives `share`; same seed and commands, same game; every new law also works when somebody else than the player proposes it.

**Conditions** (`figure`, `why`, `tryout`): the 13 names in `links.json`. **Figures for `only_if`**: `figures` in `acts.json`.

**Not there yet**: consent, parliament, other states' replies, duties on third parties (`require`), sectors, prices, harvests, war. They come back as unknown.

**Cost**: see report.md. One try-out runs on a copy of one country and feels the world as it is now; it does not see what the world answers to it.
