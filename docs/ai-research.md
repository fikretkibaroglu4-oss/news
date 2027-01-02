# Intelligent play within 1.6 GB: research report

> Work in progress, 2 January 2027. Nothing here is built into the game, nothing was trained. Method and bars: [CRITERIA.md](../research/mind/CRITERIA.md). Raw answers: `research/mind/results/`.

## 1. Why the earlier approaches failed

Checked again by running and re-reading, not taken from the earlier report.

| Cause | Evidence |
|---|---|
| **The model was too small, and the next size was ruled out by its packing** | The same questions without any form: 0.8B 13 of 48 messages understood, 4B 33 of 48. The 4B in ordinary packing needs 2.6 GB; with three-valued weights the same number of parameters fits into 0.95 GB. That packing was not looked at before |
| **The test measured filling a form, not understanding** | The 4B answers 129 of 144 questions about what was meant rightly (chance 36), yet writes only 5 of 14 practice messages into the engine's fields rightly. A plain sentence by the same model is right about 10 of 14 times. Meaning is lost on the way into the form |
| **Yes-or-no questions measured a liking for "yes"** | Earlier pairs, counted again by rank instead of by word: the 0.8B puts 45 of 60 pairs in the right order, though only 17 came out as "both right" |
| **Examples leak** | "place: country" and "until: 12", both from the example in the prompt, turned up in laws that said nothing of the kind |
| **"You" and "we" were left open in letters** | Of 10 letters the 4B misread the three where it is not said who speaks |
| **One message, one answer, no engine** | The model was asked for everything at once, also for what the engine knows better: consequences, what exists, what is missing |
| **Training taught the form** | The adapter of the earlier branch: 19 of 60 pairs against 17 without it |
