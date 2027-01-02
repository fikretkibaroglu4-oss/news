# AI evaluation: criteria, fixed before any result was read

Written and committed before the first run. Changes after that commit are listed at the end with the reason.

**What is asked.** Not "can it fill our old form", but: how much of each job the game needs can a model of this size do at all, and how much is lost to format, validation or the simulation. So every part is asked in the model's own chat format, with no adapter, the same words for every model, temperature 0.

| Part | File | What it isolates | Measure | Useful for play if |
|---|---|---|---|---|
| P pairs | `pairs.txt` (60) | understanding without any form: a true statement against the same one turned around (roles, direction, scope, condition, time, number, reference to what was said before) | ranked: true judged likelier than false (chance 50%); both: yes to the true and no to the false (chance 25%) | both ≥ 90% |
| X extract | `extract.json` (36) | putting a message into named slots (JSON, grammar-enforced, two worked examples shown) | all checks of a case pass = right. A lost or swapped element that the player would not be told about = silent error | right ≥ 90%, silent ≤ 3% |
| M mechanism | `mechanism.json` (30) | contextual reasoning: which condition of a country a never-seen measure acts on, which way, who objects | accepted sets written beforehand | ≥ 90% |
| G ground | `ground.json` (30) | which published category an unlisted group or good belongs to | accepted sets | ≥ 90% |
| C clarify | `clarify.json` (32) | whether something has to be asked: 16 that a reasonable person could carry out, 16 that they could not | AUC of the model's own certainty (no threshold to tune); needless and missed questions at the natural threshold | AUC ≥ 0.95 |
| N negotiate | `negotiate.json` (20) | what a reply does to an offer on the table: move and changed terms, over several rounds | all checks pass | ≥ 90% |

The bar comes from the owner: 17 of 18 is not good enough. No part may be dropped because every model fails it.

**Separating the causes.** P has no form at all. X has the form enforced, so nothing is lost to syntax. If P is high and X low, the form is at fault; if P is low, the model. Simulation is not involved in any part.

**Unseen.** Written for this review. Not derived from `strange.txt`, `ideas.txt` or any training data; `overlap.py` reports the largest word overlap with all of them without printing their text. After the first run the sets are spent for tuning prompts: no prompt is changed in the light of a case.

**Scoring.** Automatic checks first. Every case the checks reject is then read by hand with the model's name hidden and in random order, by one rule for all: right only if the player's whole meaning is there, in whatever slot. Both numbers are reported. The judge is the reviewer, one person, who also wrote the cases: a limit of this evaluation.

**Variants.** Qwen3.5 0.8B (Q4_K_M, the chosen baseline; Q8_0; with the step 400 adapter on P only), LFM3 1.7B (Q4_K_M, QAD Q4_0, Q8_0), Qwen3.5 2B (Q4_K_M, IQ4_XS), and if they can be reached BotPsy 0.8B and LFM2.5 1.2B Instruct. Reasoning budgets 0, 128 and 512 tokens on X and M for those that can reason.

**Cost.** Time with 2 threads on an otherwise idle machine, memory as PSS of the process at its highest, context 2048, settings as the game uses. Quality runs may use 4 threads; time is never taken from them.

**Small numbers.** With 30 cases a difference of about 7 cases or fewer between two models can be chance (two-sided, 5%). Such differences are not called better or worse.

## Added after the first three results, before running any of it
Two ways to get more out of the same model, tried on part X only, for every model that fits the memory limit, results reported whatever they are:
- `--spans`: a field can only hold words of the message. Question: how much of the failure is invention?
- `selfcheck.py`: the model judges its own readings, shown as sentences. Useful only if AUC ≥ 0.85.
Also `checks.py` (plain rules). Useful only if it catches ≥ 90% of wrong readings and flags ≤ 20% of right ones.
- Part V, 12 cases (`voice.json`): facts put into one or two sentences. Wrong if it holds a number that is not in the facts (rule), or a claim, promise or side that is not (read by hand). Good enough for play: 12 of 12 without a wrong number, at most 1 wrong claim.
- Control, added after five models: Qwen3.5 9B (Q4_K_M, about 5.7 GB, can never ship) on the same parts. If it fails as well, the test or the format is at fault and not the size of the model.
- Part T, added after BotPsy did poorly with our form, so that it is judged on its own ground: part X asked through tool calls, the way it was trained, with and without reasoning. Same checks. Other models get the same.

**Added after the automatic scores were known** (stated because it changes results): every *passed* answer of parts X and N is judged by hand too, as the checks look for words and pass turned-around meanings. Rule for all models alike: would the law built from these slots be the one the player meant? Who pays and who receives, conditions, exceptions, place and time must not be lost or reversed; odd wording is fine. Both figures are reported.
