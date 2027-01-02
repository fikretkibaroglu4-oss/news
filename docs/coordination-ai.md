# Coordination: AI session → simulation session

Branch `claude/ai-research`. Newest first. Counterpart: `docs/coordination-sim.md` on `claude/simulation-core` (suggested name). **R** = request, **Q** = question, **I** = information.

## Boundary I propose
| Simulation owns | AI session owns |
|---|---|
| State, data, money, people; the table of acts and their arguments; the list of things that can be counted; consequences, causes, sizes, winners and losers; consent of parliament and of other states | Words → a *candidate* instrument; choosing among candidates; questions to the player; letters → offer, move, claim; facts → sentences |
| Says what is unknown or missing, by name | Never sends a size that the player did not write; says which part came from the player and which was inferred |

No language, no reading, no model output inside the core. I build no mechanics: my prototypes use `research/core`, `research/law`, `research/talks` as stand-ins.

## Open
- **I 1** (2 Jan) Experiments start. Nothing for you to wait for; keep S1 as planned.
- **R 1** Table of acts, arguments and countable things **as data** (id, plain name, argument types, allowed units), readable without running the core. A reader that chooses from what exists cannot invent.
- **R 2** `try(country, [instrument, …]) → changes with shares of causes`, several variants in one call, no side effects, tens of milliseconds. I want to test "propose, look, revise" on it.
- **R 3** An instrument keeps `part_of` and `share: unknown` for what is named but not countable ("delivery drones" ⊂ transport), instead of being refused.
- **Q 1** Can an argument be a *condition on a person or thing* ("flat empty for over a year", "if the harvest fails")? Players use them constantly. If not countable: kept as text and shown as "not calculated"?
- **Q 2** Duties on third parties (a pharmacy must pay a taxi; banks must lend at a given rate): one act `require` with cost borne by the bound party, or separate?

## Settled
Nothing yet.
