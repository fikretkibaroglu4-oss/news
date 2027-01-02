# AI session: start here

**The owner's decision of 2 January 2027:** the simulation core is rebuilt. **The AI approach in [ai.md](ai.md) is not approved, nor is any training run.** Your task is a new, independent investigation: *what would make this game genuinely intelligent to play, and what can deliver it?* No model is chosen. Build nothing into the game.

Treat my work as one witness, not as the answer. It was narrow: nearly all of it asks whether a small model can turn one sentence into a form.

## What binds you, and what does not

| The owner's requirements | Only my conclusions: confirm, change or refute |
|---|---|
| Whole game with AI at most 2 GB (1.6 until 2 January 2027), weak PCs, no graphics card; Windows, macOS, Linux | The game must be complete without AI |
| The model never supplies facts or quantities | The engine also decides direction, winners and losers |
| No hardcoding, no rules for test cases, no needless questions, nothing wrong with confidence | The player confirms every reading in a form with slots |
| Player-written laws use the same mechanics as all others | One message, one reading, one shot |
| `ideas.txt` and `strange.txt` stay locked: no training, no rules, no tuning | Speech from written sentences, no model |
| No training without approval; no outside costs | The split of the memory between game, AI and reserve |
| Brutal honesty | Qwen3.5 0.8B as yardstick |

## Permanent development principles
Set by the owner on 2 January 2027. They hold for every session and every part of the project.

- **Find problems yourself.** Take responsibility for discovering them; do not rely on the owner to question the work.
- **Before significant implementation:** challenge your assumptions, look into alternatives, and establish what evidence would show that your approach is wrong.
- **After implementation:** actively try to disprove your own conclusions. Look at edge cases, unintended consequences, hidden assumptions, artificial constraints and interactions with other systems.
- **Check the tests.** Verify that they measure what they claim. Where appropriate, introduce controlled failures in isolated copies to confirm that the tests detect them.
- **Independent review** before a substantial milestone is called complete: use a reviewer subagent where available. Give it the original requirements and the implementation without steering it towards your conclusions. It critically investigates correctness, architecture, realism, gameplay and quality of verification.
- **Settle what it finds.** Investigate and resolve legitimate findings independently, repeat verification after significant corrections, and document honestly whatever stays unresolved.
- **Implementation, correctness, realism and actual gameplay quality are four different things.** Never assume that one proves the others.
- **Use your own judgement throughout.** Do not wait for the owner to name obvious next steps or to question questionable decisions.
- **In proportion.** Apply this according to the significance of the work: no needless bureaucracy, excessive narration or wasted context.

## Permanent requirements for play and AI
Set by the owner on 2 January 2027, evening. They hold for every session.

**Independent political actors, no yes-men.** Ministers, advisers, opposition leaders, foreign governments and other political actors can challenge the player's decisions, name flaws, explain risks, disagree and propose alternatives, out of their knowledge, interests, ideology, responsibilities and circumstances. The same holds for diplomacy, military decisions, economic policy and every other political interaction.
- Advice is not authority. An economically disastrous but legally possible law can be explained as a terrible idea, exactly and with reasons, and the player may still submit it to parliament, seek support for it and face the consequences. Player agency is preserved.
- Do not manufacture disagreement. Do not artificially weaken political actors either.

**Optional internet access**, part of the AI architecture, for unfamiliar concepts, economic activities, legislation, historical precedents, official statistics and other information that genuinely improves understanding and play.
- Reliable primary sources first; verify; give sources and dates where relevant; protect the player's privacy.
- Real-world information and the evolving simulation stay distinct. Never silently overwrite simulated history, never introduce future knowledge.
- The game stays fully playable offline without losing its fundamental abilities.

**Memory: 2 GB for the whole game including AI** (replaces 1.6 GB). More memory is allowed, not a thing to be used up. Models and designs excluded under the old limit are to be assessed again.

## Before you begin

```bash
git fetch origin claude/architecture-review claude/serene-bardeen-mcsj7w
```
Start your branch from `origin/claude/architecture-review`; merge nothing. Look at the present AI code in a second folder:
```bash
git worktree add ../ai-code origin/claude/serene-bardeen-mcsj7w
```
Read: `CLAUDE.md` and `docs/ai-interface.md` there, then [open.md](open.md), then [ai.md](ai.md) as a preliminary study, [architecture.md](architecture.md) §2, 4, 7 and 9 for what the world will offer. The older `docs/continue-ai.md` there is out of date.

## Order of work

1. **Say what intelligent play is**, in scenes a player would notice, before naming any technique. For instance: an idea nobody foresaw is understood and has fitting consequences; rivals pursue aims of their own, remember, and answer what *this* player did; a minister objects to the point; talks move because of arguments; surprises have causes. Decide how each would be recognised and measured. Language may be the smaller half.
2. **Repair the test.** The 9B control failed too (27 of 36), so form, wording or cases share the blame. Find out which. New unseen cases, also careless, short and mixed-language ones; judge without names, if possible a second person. Commit criteria first; justify every bar as in [s1-acceptance.md](s1-acceptance.md).
3. **Cheapest first.** Each of these is open, none was tried here:

| Family | Question |
|---|---|
| No model: rules, grammar, word lists | How far does it get? What does a model add beyond it? |
| Small steps: one question per field, or choosing among candidates the engine offers | Is understanding there, but lost in the form? |
| Several readings, asking only where they differ | Can doubt be recognised? |
| Turns with the engine: propose, see the consequences, revise | Does the simulation help the model to understand? |
| Ready-made small models: entailment, tagging, similarity, ranking | More understanding per MB? |
| Planning by search and forecast, memory, aims, beliefs | Which intelligence needs no language model at all? |
| A model leading a minister or state among options the engine allows | Is it better than search, or only different? |
| Cheap way first, heavy one only in doubt; loading on demand; a smaller game | Does a 1.7B to 2B model fit after all? |
| Reasoning with 128, 512, unlimited tokens | Only 384 was tried, and it ran out |

4. **Combine the best, and try it as play**: whole scenes from message to consequence, with real times and memory, game and AI together. The new core does not exist yet: use `research/core` and `research/law` as stand-ins, and say so.
5. **Report**: what was tried with all failures, what is best supported, what is not known, what training could add and what it would cost, and what the owner has to decide. Then **stop**.

Training a tagger, an adapter or anything else: prepare the question, data plan and stop rule if it looks worth it, and **ask first**.

## The interface is not fixed

The `reading` format in architecture §9 is withdrawn as a contract. The simulation session builds without it and keeps the door open: acts with named arguments, unknown ones returned by name, free trying out of incomplete and parallel variants, everything visible available as data, one set of commands for player, ministers and states, replay without a model. If your findings need more or something else, write it into `docs/ai-needs.md` on your branch, with the reason. It is settled together only after the owner has decided.

## Tools here

`research/ai/`: `run.py` (parts P X M G C N V T), `score.py`, `judge.py` (rejected answers, no names), `accepted.py` (passed answers), `slots.py`, `speed.py` (time and peak memory on a quiet machine), `cpu.sh` (older processors), `pull.py` (models), `memory2.sh` (game and model together; goes into `tools/` of the AI branch). Each explains itself in its first lines. All cases there are spent.

[llama.cpp b12651](https://github.com/ggml-org/llama.cpp/releases/download/b12651/llama-b12651-bin-ubuntu-x64.tar.gz). Models used:

| Model | From |
|---|---|
| Qwen3.5 0.8B, 2B; LFM3 1.7B; Gemma 3 1B | Docker Hub through `pull.py`: `ai/qwen3.5` tags `0.8b-q4_K_M`, `0.8b-q8_0`, `2b-iq4_XS`; `ai/lfm3` tags `1.7b-q4_K_M`, `1.7b-qad-q4_0`; `ai/gemma3` tag `1b-q4_K_M` |
| Qwen3.5 9B (control) | [unsloth/Qwen3.5-9B-GGUF](https://huggingface.co/unsloth/Qwen3.5-9B-GGUF), `Qwen3.5-9B-Q4_K_M.gguf` |
| BotPsy | [qvac/BotPsy-0.8B-GGUFs](https://huggingface.co/qvac/BotPsy-0.8B-GGUFs) |
| LFM2.5 | [LiquidAI/LFM2.5-1.2B-Instruct-GGUF](https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct-GGUF) |

```bash
python3 research/ai/pull.py ai/qwen3.5 0.8b-q4_K_M models/qwen35-08-q4
```

## Traps already found
- Checks that look for words pass turned-around meanings. Read passed answers too.
- Examples in the prompt leak into answers ("plastic bags from 2029").
- Yes/no questions look good one by one; count both members of a pair.
- Asked for better or worse, models mostly say "worse".
- As tool calls, small models refuse and invent sums.
- Time only on a quiet machine; `tools/memory.sh` adds up every `llama-server` running.
- Without `--jinja`, `-cram 0` and `--no-repack` figures do not match the game's settings.
