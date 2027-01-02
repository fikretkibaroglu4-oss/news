# What the AI side needs from the simulation core

For the simulation session and the owner. Based on experiments in `research/mind/`; each need names the finding behind it. Nothing here is settled until the owner has decided. Order = importance.

| # | Need | Why (finding) | State on `claude/simulation-core` |
|---|---|---|---|
| 1 | Acts, arguments, units and filters **as data**, readable without the core | The grammar that holds the model to what exists is built from that file; nothing is written twice | there (`acts.json` v1) |
| 2 | **Trying out** many variants without side effects, same luck for all | Ministers and other states can choose by search: 15 ms per law over four years, so no model is needed for choosing | there (`Core.tryout`) |
| 3 | What is missing or unknown comes back **by name**, never as an error, never filled in | It becomes one short question to the player. The model must not guess it | there |
| 4 | Every figure carries a sign: **up is good / bad / open**, and for whom | Small models mostly say "worse" when asked for good or bad | half there: `better` in `links.json` for conditions; missing for the headline figures (debt, inflation ...) |
| 5 | Every outcome names **who gains and loses most**, in plain groups | Speech, ministers and opponents argue from it; facts must come from the engine | asked (R 4) |
| 6 | **Causes as links**: this figure moved because of that act, by this much | An argument in talks or parliament is checked against a true fact; a false one must do nothing | planned with Q 1 |
| 7 | An act **`activity`**: a named thing that people do, which the core does not know (circuses, pavement cafés, drones), with who does it, roughly how many, and signed links to known figures | This is the only way for laws nobody foresaw. The model may propose *which* figure is linked; size class and sign are the engine's, shown to the player, and small by default | not there; proposal below |
| 8 | **Promises and deals** as records: who owes what to whom, until when, kept or broken | Memory and trust need no model: `research/mind/rival.py` | later step of the core |
| 9 | Commands the same for player, ministers and states | So that a reading, a search and a rival speak one language | there |

## Proposal for 7, in the shape of `acts.json`

```json
{"act": "activity", "name": "keeping circus animals", "change": "stop | less | more | start",
 "who": {"firms": "circuses"}, "size": "tiny | small | large", "said_by": "player | inferred",
 "links": [{"figure": "jobs", "sign": "+"}, {"figure": "animal welfare", "sign": "-"}]}
```
- A link says what *more of the activity* does. The engine turns it round for "stop" and "less". So the model is never asked about the effect of a ban, where it errs more often.
- `size` is a class, not a number, and never above what the core allows for something it cannot count. Its effect is shown as uncertain.
- A figure the core does not keep (animal welfare) is kept by name, can be mentioned in speech and by groups, and moves nothing.

## What the core will never get from us
Sizes, facts, probabilities, or a choice nobody can trace. A command sent by a model is marked with what the player wrote and what was inferred.
