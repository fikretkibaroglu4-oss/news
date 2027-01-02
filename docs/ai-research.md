# Intelligent play within 2 GB: research report

> Work in progress, 2 January 2027. Limit raised from 1.6 to 2 GB by the owner that evening. Nothing here is built into the game, nothing was trained. Method and bars: [CRITERIA.md](../research/mind/CRITERIA.md). Raw answers: `research/mind/results/`.

## 1. Why the earlier approaches failed

Checked again by running and re-reading, not taken from the earlier report.

| Cause | Evidence |
|---|---|
| **The model was too small, and the next size was ruled out by its packing** | The same questions without any form: 0.8B 13 of 48 messages understood, 4B 33 of 48. The 4B in ordinary packing needs 2.6 GB; with three-valued weights the same number of parameters fits into 0.95 GB. That packing was not looked at before |
| **The test measured filling a form, not understanding** | The 4B answers 129 of 144 questions about what was meant rightly (57 when the message is withheld), yet writes only 5 of 14 practice messages into the engine's fields rightly. A plain sentence by the same model is right about 10 of 14 times. Meaning is lost on the way into the form |
| **Yes-or-no questions measured a liking for "yes"** | Earlier pairs, counted again by rank instead of by word: the 0.8B puts 45 of 60 pairs in the right order, though only 17 came out as "both right" |
| **Examples leak** | "place: country" and "until: 12", both from the example in the prompt, turned up in laws that said nothing of the kind |
| **"You" and "we" were left open in letters** | Of 10 letters the 4B misread the three where it is not said who speaks |
| **One message, one answer, no engine** | The model was asked for everything at once, also for what the engine knows better: consequences, what exists, what is missing |
| **Training taught the form** | The adapter of the earlier branch: 19 of 60 pairs against 17 without it |

## 2. Political actors without yes-men

**Finding: independence does not come from the language model. It comes from giving every actor interests and letting the simulation work out what a plan does to them.** An actor is a row of data: duties, whom they stand for, beliefs, own field of work. No actor has a rule about the player, none is told to object or to agree.

Measured (`actors.py`, 9 actors, 18 laws, 3 countries, real new core; expectations and controls written beforehand):

| Question | Result |
|---|---|
| Do they take the position an observer would expect of the office? | **140 of 153** (bar 138) |
| Does the test notice yes-men and grumblers? | yes: always agrees 57, always objects 66, profiles swapped 22, by chance 55 |
| Do they all object to a ruinous law? | No. Finance minister and lenders always do; whoever gains says so. 200 dollars a month for everybody in Brazil: debt +54 points, yet extreme poverty nearly gone |
| Manufactured disagreement? | No actor objects to more than half of the laws; the neighbour has no view on 51 of 54, because 51 do not touch it |
| Do objections come with a better way? | 129 of 142, keeping at least half of what the player was after; 127 of them still better under other luck |
| Can the player go ahead? | The core carried out every law, the ruinous ones too |

Where expectation and actor differ, the actor is sometimes right: 15 dollars for whoever lives on less than 4 dollars a day moves nobody in Germany, since nobody there lives on that.

**Limits.** I wrote both the profiles and the expectations, so this shows that the method works, not that these nine are good characters. Small true effects are understated: the minister of health has no strong view on a smoking ban that saves lives slowly. Four years is short for that. Beliefs that differ from the truth, war, parliament and loyalty are not in the first core, so military advice is **not tested**.
