# Continuing the AI work in a fresh session

Read `CLAUDE.md` first, then this, then `docs/custom-laws-audit.md` (faults, results, proposed architecture) and `docs/ai-interface.md` (what the code does today).
Branch `claude/serene-bardeen-mcsj7w`. No pull request and no release unless the owner asks. Do not change files of the simulation session (list in `ai-interface.md`).

## What the owner wants
A player writes a law, an offer or an answer to an event in their own words, and the country reacts believably. Not a chatbot, not a list of options, no advisor page, nothing Insights
already does. The model understands; the simulation computes. Under **1.6 GB** for game and model together on a weak processor. Model chosen by the owner: Qwen3.5 0.8B, 4 bits
(532 MB); a larger one only for a really significant gain. Quality over quantity, no failure accepted, needless questions are failures, brutal honesty.

## Where it stands
- **Written and working as code:** draft laws, changing and ending laws, talks with terms and counter-offers, own answers to events, their pages, contract tests (`tests/suites/terms.gd`, `study.gd`).
- **Not good enough to play:** the model gets 4 of 18 unusual messages right at step 200, 9 at steps 400 and 600 (audit, section 1); the engine gives absurd results even for right readings (audit, section 2).
- **Waiting for the owner:** section 4 of the audit, the architecture that replaces size words and effect points. Nothing of it is built. Do not build before the owner agrees.
- **Not started:** parties and ministers in the player's words; packaging the model with the game (`tools/mind/get.sh` is named in `tools/memory.sh` but does not exist, `tools/release.sh` does not pack it).

## Decisions, with reasons
- Model in its own process (`llama-server`), so a crash or long answer never stops the game. Adapter on top of the published model, so the published part stays as it is.
- The adapter is off (scale 0) for the older yes/no questions, whose behaviour was measured without it.
- Small tasks with fixed forms (law, talks, meaning, stake, ideas, place) instead of one large answer: short context, quick answers, each can be checked.
- Player-written laws use their own random numbers, so that they do not shift the rest of the game.
- Meaning is checked, not words: only numbers must come from the player. Everything inferred is shown and can be struck out.

## Tried and rejected
- Judging prepared decisions with the model: 75 of 90 right, still only a list of options.
- Bigger models (2B, 4B): up to 2.9 GB for the model alone. Smaller ones: overruled by the owner.
- An advisor page; a check that every word must come from the player's text (owner: that makes it an extraction system).
- Finishing the first adapter (`ad1`): trained for judging, stopped when the aim changed. It was not kept in the repository, nothing depends on it.
- Size words chosen by the model ("tiny", "few"): the owner forbids quantities from the model. Still in the code and in the training data, to be removed.
- Lowering the chance to pass as a cure for absurd laws: a ruinous law may be popular and pass.

## Files kept for training (`tools/mind/`)
- `gold*.txt`, `places.txt`: examples written by hand. `examples.py OUT [OLDER.jsonl]` checks them and writes the training set.
- `runs/ad2/train.jsonl` (3,614 rows) and `dev.jsonl` (166): the exact sets of the present run. 600 rows are judging questions from the older run (`OLDER.jsonl`), kept only here.
- `runs/ad2/STEP/adapter_model.safetensors`: full precision, for training. `adapter.gguf`: the same in 16 bits, for the game. Checksums in `runs/ad2/SHA256SUMS`.
- `runs/ad2/results/`: every raw output. `loss.txt`: loss by step.
- Diagnostic set `game/tests/strange.txt`; locked final test `game/tests/ideas.txt` (sha256 d1da6fa8fce56f96…), never run with a model so far. No text of either is in the training data (checked).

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

## What depends on the simulation session (`claude/funny-darwin-ttd27g`)
It is auditing the same systems and plans bills with stages (`sim.s.bills`), situations and treaties as objects. Our part uses `Sim.passing`, `SimImpact.fit`, `SimEffects.estimate`, `SimBudget`, `SimNeeds.survey`.
Agreed between the sessions on 1 January, **not approved by the owner**: votes party by party (its unapproved patch has `SimParliament.chance(sim, dispute, stand)`; `SimMade.chance` then goes), tax bases added once in the budget
module, sizes by money and people reached through conditions, one shared read-only table of people and branches (columns in our audit, section 4). Its documents: `docs/simulation-audit.md` and `docs/continue.md` on its branch;
raw results on `claude/simulation-audit-backup`, never to be merged. The format of effects will change; that session wants to agree it with us before building. Do not rely on `SimEconomy.diminish`.

## Web access: what there was, what is left
Findings only, nothing was changed or built.
- **The first AI (3.7 MB network) had it, in a narrow form**: "Online mode", experimental, **off by default** (`app/sources.gd`, `data/sources.json`, Settings). The network never searched or read the web. It only helped to find
  which of 58 listed topics a question was about. Code then put an address together from a fixed list and a country code, read one figure by fixed rules, checked it and showed it beside the answer, with source and date.
  The player's words were never sent, and nothing entered the simulation. Ten sources are listed; three ever worked and are on (UN, Inter-Parliamentary Union, World Bank).
- **Still there, unchanged:** the same file, topics and switch, for questions, the cards of prepared decisions and the offices.
- **Not connected to the new AI:** player-written laws, talks and answers to events never use it, and the language model never sees a figure from it. The local model process itself has no web access.
- **With and without:** never compared. Every test of Qwen ran without it. There is nothing to switch on for the model yet, so such a test needs work first.
- Worth knowing before anyone builds it: figures for laws should come from the shared table (audit, section 4), which works offline and keeps saves repeatable. Online figures in the simulation would make two players' games differ.
  Online facts could help with what no table covers ("how many beekeepers"), but the present sources hold national statistics, not such things.

## First alternative model to test: `qvac/botpsy-0.8b`
Named by the owner. **Nothing about it has been checked**: whether it exists under this name, its licence, its base, its format, or whether this environment can reach it (Hugging Face is not among the allowed hosts).
Test it before any further training: 4 bits, same pipeline, `strange.txt` in the modes `plain` and `shown`, `pairs.py` with scale 0, memory and times, next to the untouched Qwen in the audit's table. An adapter
trained for Qwen does not fit another model. Same rules: judge by hand, never train on the two test files.

## Unfinished checks
- **Memory and speed of the exported game with this adapter: not measured.** The last figure, 1,237 MB at most (game 526, model 711; Linux, drawn by the processor), is from before the laws, the talks and the
  merged economy. Whether the present version stays under 1.6 GB is therefore not known. `tools/memory.sh` runs the game by itself with `game/tests/memory_player.gd`, which still writes the old kind of orders and reads `Draft.results`; it has to write laws (`Draft.law`) and talks (`Talks.send`).
- Windows, macOS and a really weak computer: never tested. All times are from 2 threads of a cloud machine; a whole law takes 4 to 11 seconds because it needs two to seven answers.
- The untouched model was compared on the diagnostic set only, not on `dev.jsonl`.
- Forty statement pairs are too few; more pairs, written before looking at results, would show whether training changes understanding.
- The locked test has never been run. Run it once, when everything else is done.
- Pages for laws and talks were looked at with a stand-in model, never with the real one. An own answer to an event was never looked at as a page.

## Next, in this order
1. The checks above, memory first.
2. The owner's word on the architecture, then build it in the order given there.
3. New training targets: no sizes, no reach; pairs that differ only in who gives and who gets; more unusual laws and talks. Never from the two test files.
4. Every row in the audit's table of engine faults gone, checked with `given`. Talks with a term nobody knows must never end in silence.
5. Parties and ministers. Packaging. The full test suite and `tools/check.py` have not been run since the merge of the economy.
