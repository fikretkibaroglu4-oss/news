# What is asked, and the bars, fixed before any run (2 January 2027)

The earlier test asked whether a model can fill a form. Here each question is separate, so a failure can be placed.

| Part | Set | Isolates | Right means | Chance |
|---|---|---|---|---|
| **U** understanding | `tests/final.py`, 48 messages, 3 questions each with 4 answers | does the model know what was meant, with no form to fill. Every answer stands once in each place and the chances are averaged, so a liking for A or for "yes" cannot help or hurt | all 3 questions of a message | 1.6% |
| **R** reading | same 48 | can the meaning be written down so that the engine can use it, in the old form and in a new one | judged by hand without names, in random order, identical answers once: would the law, offer or act built from it be the one meant? | ~0 |
| **K** context | `tests/context.py`, 12 pairs | same decision, two countries, different right answer: does the situation count, or only the sentence | both of a pair | 6% |

**Is the test itself fair?** U, R and K count as fair only if a reader who knows nothing of the answers gets ≥ 90% right. That is checked with the strongest models this machine can hold (far too big to ship) and by writing every gold reading in the new form. Questions that two strong models both answer "wrongly" are listed and looked at; they are not removed from the score, but reported.

**Meaning apart from form and from corrections by the engine.** Every R result is reported in three columns: the raw answer of the model; after the engine's own corrections (which ones is listed); and share of answers that were at least valid in form. Only the first is called understanding.

**Controls that must be there.** A reader without any model (rules and word lists); the untouched 0.8B of today; the same architecture at 4B unpacked and at 9B.

**Small numbers.** 48 messages: a difference of under about 9 messages can be chance (two-sided 5%, paired differences judged with the sign test). Said where it applies.

**Use of the sets.** `tests/dev.py` for trying things out. `final.py` and `context.py` only for frozen configurations; each run is listed in the report, also bad ones. After the report they are spent.

**Bars.** For acting without confirmation: 95% right and no silent error above 1%. For a draft that the player reads back and mends: 80% right at first reading. Why 80%: one mend in five messages; below that the player writes to a secretary who mostly mishears. Both are judgements, not facts.

**Play parts** (talks, rivals, consequences) are measured by what happens, not by wording: does changing one true fact change the outcome in the right direction, does a false or irrelevant argument change nothing, does a broken promise matter later. Bars stand beside each experiment in its file, written before its run.

## Changes after this commit

- 2 January, before any run of them: part **E** consequences (`tests/mech.py`, 24 activities under two opposite laws) and part **P** play skills (`tests/play.py`: 16 arguments to be tied to a fact the engine knows, 12 decisions seen by two audiences). Bar for use in play: 90%. Part U had been run on dev.py, and U and K on the untouched 0.8B, when this was written.
- The simulation session asks that "do consequences make sense" is not measured on `research/core`, whose sizes are not calibrated. Followed: directions are judged against answers written beforehand, never against that prototype.
- 2 January, each written and committed before its first run: `tests/ground.py` (free words to laws in the exact shape of the new core, scored by program; six cases were added to its DEV part after the first look at the 4B, the locked part was not touched), `tests/voice.py` (ministers), `plan.py` and `rival.py` (bars in their first lines), `tests/apply.py` (part **L**: the law stays in the player's words and is asked about cases; bar 90% of single cases), `tests/context2.py` (fresh pairs for part K, because the 4B has seen the first set).
- FRAME=1 names the two sides of a letter ("we, the government of ...") instead of leaving "you" and "we" to the model. Found on dev; reported beside the run without it.
- 2 January, found by `selfcheck.py` after the first runs: in part U the right answer is often the longest (66 of 144 by always taking the longest; chance 36). The bars stay, but every U and L result is now read against a **blind control**: the same model, the same questions, the message withheld. Only what lies above that counts as understanding.
- `tests/wild.json`: 48 messages worded by a 9B model from laws drawn by a program, because I wrote both `tests/ground.py` and its reader. Dropped by hand before any reader saw them: messages that do not say what the law says.
- 2 January, evening, new requirements of the owner (independent actors, optional internet, 2 GB): `tests/stances.py` with `actors.py` (actors without a model, controls that must fail), `yes.py` (is the model itself a yes-man), `tests/lookup.py` with `lookup.py` (does looking up help), `outside.py` (rules for the internet, each with a planted fault). Bars in their first lines, committed before the first run. After the first run of `actors.py` the measure "keeps half of what the player wanted" was corrected, because it left money aside (136 of 142 before, 129 after).
- **Memory: 2 GB for game and AI.** Game alone 489 MB, reserve 100: the AI may take about 1,400 MB at its highest, the operating system's share of files included. Everything between 1,010 and 1,400 is assessed again: 4B in three values with the quicker packing, 8B with one bit, Gemma 4 E2B, Qwen3.5 2B, LFM3 1.7B.
- **Frozen** 2 January: `ground.py`, mode `roles`, after five rounds on the ten practice cases (one 5, fields 6, ask 5 then 7, roles 6 then 8 of 10, one more repair). It now goes to `tests/wild.json` and to the locked part of `tests/ground.py`, each once. Practice figures are not results.
- **Blind control of part U** (4B, message withheld): 4 of 48 messages, 57 of 144 questions. With the message 33 and 129. So the set measures understanding in the main; 87 questions cannot be guessed, 74 of them are answered rightly with the message.
