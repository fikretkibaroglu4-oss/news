# The language model: results, files, how to repeat everything

Reference. Start at [docs/continue-ai.md](../../docs/continue-ai.md).

## Results

Diagnostic set: 18 unusual messages in `game/tests/strange.txt`, never trained on. Same pipeline, same settings, 2 threads, training paused. "Right" means the draft says what the player meant; judged by hand, strictly.

| | Untouched, our prompt | Untouched, form explained and examples shown | Step 200 of 919 | Step 400 | Step 600 | Step 800 | End (919) |
|---|---|---|---|---|---|---|---|
| Draft right | 0 | 1 | 4 | 9 | 9 | 10 | 9 |
| Partly right | 0 | 4 | 6 | 7 | 5 | 5 | 6 |
| Wrong, or nothing usable | 18 | 13 | 8 | 2 | 4 | 3 | 3 |
| Statement pairs told apart (40, half by luck) | 32 | same model | 29 | 33 | 33 | 31 | 31 |
| of them with both answers right | 5 | same model | 0 | 12 | 17 | 14 | 13 |
| Time of one answer: half within, slowest | 3.7 s, 14.0 s | 1.3 s, 16.8 s | 1.5 s, 3.9 s | 1.6 s, 3.5 s | 1.5 s, 3.4 s | 1.4 s, 3.1 s | 1.4 s, 3.1 s |

- **The training mostly teaches the model to express what it already understood.** Drafts go from 0 to 9 right, and not by form alone: at step 400 the airlines pay and the farmers
  receive, and Iceland's and Egypt's sides are right, in sentences unlike any in the training data. But asked without any form (is this statement right, or the same turned around?) the
  model hardly changes: 32 pairs untouched, 29, 33. Forty pairs are too few to see small differences. Nothing shows that it understands more than before.
- The untouched model mostly repeats the sentence as prose, which looks like understanding and is not. It contradicted itself on the airport farmers. With the
  form explained it fills every field and invents sums and years.
- Step 200, right: the change "1200, within 10 km", the actors, the house, the pardon. Worst: pays the rich for "Make the rich feel it"; lets farmers pay for
  their own noise money; pays lottery winners; pays the submarines; all three talks lose or swap a side.
- Its reasons ("why") are mostly nonsense: "Grandparents can care for their own children, and some employers want to hire them."
- Step 400, still wrong: swaps the wage tax for land as "untax wages, only land"; gives the submarines a duty. Partly: ignores "make it 1200" and keeps 900 **without a word**; loses "halved",
  the school gardens, "instead of the parents", that grades end, and that students study with *us*. "Make the rich feel it" is now taken as a wish, but the three ideas offered are about pensions.
- **Step 600 is not better than step 400**, although the loss fell from 0.52 to 0.27: the second pass learns the examples, not the skill. New right: the hedge, the honey, 1200. Newly wrong: patients are paid to
  read to actors, the state pays the companies for their e-mails (both right at 400), the airlines drop out of the changed law, submarines become "a boat for every homeless person".
- Step 800: new right are the submarines and, again, the e-mails. Still wrong: patients paid to read, land tax lost, and a needless question ("Which of your laws do you mean?") for the school grades. The airlines
  no longer pay at all, and half of the Mongolian offer vanishes. One message more or less is chance, not progress.
- End: still wrong are the land tax, the patients paid to read, and the pardon, where the page shows **nothing at all**, no draft and no question. Since step 400 messages only trade places between right and wrong.
  If one adapter is needed, take step 400 (fewest wrong); the difference to the others is within chance. The run is finished, nothing has to be resumed.
- On dev examples of the known kind (`results/dev-200.txt`) it fills laws to 0.70 and changes to 0.82 by field. That flatters it: unusual ideas do far worse.

## Files
- `gold*.txt`, `places.txt`: examples written by hand. `examples.py OUT [OLDER.jsonl]` checks them and writes the training set.
- `runs/ad2/train.jsonl` (3,614 rows), `dev.jsonl` (166): the exact sets of this run; 600 rows are judging questions that exist only here. 1,112 rows (`place`) teach size words, which the model may no longer use.
- `runs/ad2/STEP/adapter_model.safetensors`: full precision, for training. `adapter.gguf`: the same in 16 bits, for the game. Checksums: `runs/ad2/SHA256SUMS`.
- `runs/ad2/results/`: every raw output. `loss.txt`: loss by step.
- Locked final test `game/tests/ideas.txt` (sha256 d1da6fa8fce56f96…), never run with a model. No text of either test is in the training data (checked).

## Doing it again
Machine: 4 cores, 16 GB. Needs Godot 4.8, and Python 3.12 with torch 2.15 (processor build), transformers 5.27.1, peft 0.22, safetensors, gguf, sentencepiece (conda-forge and pip).

Original weights, 1.7 GB, into `./base` (sha256 of the weights 04b1c301231dd422…):
```bash
python3 tools/mind/pull_base.py
```
Training from the start, about 100 minutes, 11 GB:
```bash
python3 tools/mind/train.py base tools/mind/runs/ad2/train.jsonl out 2
```
Going on from a checkpoint (here step 200; the last number is the step):
```bash
python3 tools/mind/train.py base tools/mind/runs/ad2/train.jsonl out 2 tools/mind/runs/ad2/200 200
```
Run `ad2` was started with an older script that kept only the adapter, so this starts the optimizer afresh: close to the unbroken run, not the same. Every later run also writes
`state.pt` (optimizer, random state, step; the learning rate follows from the step) and then goes on exactly: on a small test model the difference to an unbroken run was 0.

Model for the game, 532 MB (sha256 bd258782e35f7f45…), is the package `ai/qwen3.5:0.8b-q4_K_M` on Docker Hub. Runtime: llama.cpp release **b12651** (commit f5e6915c28f1), ready-made for Linux, Windows and macOS
on its GitHub releases page; the tests here used our own build of the same commit. Adapter for the game, with that source:
```bash
python3 convert_lora_to_gguf.py --base base --outfile adapter.gguf --outtype f16 tools/mind/runs/ad2/200
```
Put `model.gguf`, `adapter.gguf` and `llama-server` with its libraries into one folder (`MIND` below), then, with every step of thought shown:
```bash
STATECRAFT_MIND=MIND godot --headless --path game -s res://tests/trace.gd -- res://tests/strange.txt trained
```
Instead of `trained`: `plain` (untouched model), `shown` (untouched, with the form explained), `given` (right answers, no model), `bare` (the same without readings). Statement pairs, with a server running on port 8120
(`llama-server -m model.gguf --lora adapter.gguf --port 8120 -c 4096 -np 1 -t 2`), last number 1 with and 0 without our training:
```bash
python3 tools/mind/pairs.py 8120 1
```
Stop training while measuring speed. Judge drafts by hand: field scores (`dev.py`) flatter.
