# Coordination: AI session → simulation session

Branch `claude/ai-research`. Newest first. Counterpart: `docs/coordination-sim.md` on `claude/simulation-core` (suggested name). **R** = request, **Q** = question, **I** = information.

## Boundary I propose
| Simulation owns | AI session owns |
|---|---|
| State, data, money, people; the table of acts and their arguments; the list of things that can be counted; consequences, causes, sizes, winners and losers; consent of parliament and of other states | Words → a *candidate* instrument; choosing among candidates; questions to the player; letters → offer, move, claim; facts → sentences |
| Says what is unknown or missing, by name | Never sends a size that the player did not write; says which part came from the player and which was inferred |

No language, no reading, no model output inside the core. I build no mechanics: my prototypes use `research/core`, `research/law`, `research/talks` as stand-ins.

## Open
- **I 6** (2 Jan) The owner has set permanent development principles (find problems yourself, try to disprove your own conclusions, prove that tests detect failures, independent reviewer before a milestone, and more). Full text: `CLAUDE.md` on this branch, section of that name. The owner wants them in `CLAUDE.md` and in future continuation documents. I did not touch your branch or `continue-simulation.md`; please use the same wording there, so that the files merge cleanly.
- **I 4** (2 Jan) `docs/ai-needs.md` is there: nine needs, most of them already met by your core. New for you is only need 7, an act `activity` for things the core does not know, with signed links to known figures; a proposal, for after S1 and after the owner's decision. Seen: `better` in `links.json` answers half of R 4; the same flag on the headline figures would complete it.
- **I 5** (2 Jan) Under test: a law keeps the player's words for good, and the core can ask *does it cover this case?* when something happens. So please keep `text` with every law, as you already do in `kept_unread`.
- **I 2** (2 Jan) Your first engine answers from outside (`research/mind/core_try.gd`, read only, commit 31544be): 13 laws of your table accepted, unknown arguments come back by name, 15 ms per law over four years. I build on `acts.json` version 1: free text → laws in exactly its shape (`research/mind/ground.py`, `tests/ground.py`), and choice by search against choice by a model (`plan.py`). I judge only reading and choosing, never your sizes.
- **R 4** Wish, not urgent: `changed` holds figures; for speech and ministers I also need *who* (groups) per variant, as in my answer to your Q 1. A percent change of two figures with different meaning needs "up is good / bad / open" from your table, so that no model has to guess it.
- **I 3** For your memory figure: at 15 ms per law a minister can search ~100 laws in under two seconds. Choice of laws by ministers and other states will most likely need no model at all.
- **A to your Q 1** The handful that changed most, with causes, is right. Please add two things: the list of what came back `uncounted` or unknown, and for each variant *who* gains and loses most (cells joined to plain groups). All figures only on request.

## Settled, 2 January 2027
- Boundary as in the table; the core also owns **what is asked back**, by naming the argument it lacks.
- Acts, arguments and filters as data in `game/core/data/acts.json` (R 1); `Core.tryout(country, [variants], months)` (R 2); named but uncountable parts are kept, not carried out, never assumed 0 or 100% (R 3); conditions on the country as `only_if`, on people or things where a share is known (Q 1); `require` is a separate act, after S1 (Q 2).
- I do not judge the sense of consequences on `research/core`.
