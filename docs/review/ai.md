# AI: preliminary study

> **The owner did not approve the approach in §6, nor any training (2 January 2027).** Kept as evidence. The AI session looks for alternatives on its own: [continue-ai.md](continue-ai.md). What was not tried: [open.md](open.md).

**Answer first.** None of the models that fit into 1.6 GB understands unusual orders well enough to act on its own: the best that leaves room for the game reads 17 of 36 rightly, the bar is 33. Neither double the size, nor reasoning, nor more bits, nor tool calls closes that gap. A control of 9B, far too big to ship, reads 27: so size does matter. But the control misses the bar as well, and by the rule fixed beforehand that means part of the fault lies in my form, prompt or cases, not only in the size of the models. So no model is chosen. My proposal, not approved: a game complete without a model, which may fill in slots that the player checks.

Criteria were written and committed before the first run ([CRITERIA.md](../../research/ai/CRITERIA.md)); what was added later is marked there. All cases are new; likeness to `ideas.txt`, `strange.txt` and the training data was checked by word overlap only, without reading the locked file. Raw answers: `research/ai/results/`.

## 1. Models

| Model | File | Licence | What it is |
|---|---|---|---|
| Qwen3.5 0.8B (base of today) | 4 bits 0.5 GB, 8 bits 0.8 GB | Apache 2.0 | general, can reason |
| Qwen3.5 2B | 1.1 GB (IQ4_XS) | Apache 2.0 | same, larger |
| [BotPsy 0.8B](https://huggingface.co/qvac/BotPsy-0.8B-GGUFs) | 0.53 GB | Apache 2.0 | Qwen3.5 0.8B trained on for tool calls; made to reason first. Its page reports 44.0 against 23.4 for its parent on a tool benchmark |
| [LFM2.5 1.2B Instruct](https://huggingface.co/LiquidAI/LFM2.5-1.2B-Instruct-GGUF) | 0.7 GB; also "QAD", trained for 4 bits | LFM 1.0: commercial use only below $10M yearly revenue | quick, small |
| LFM3 1.7B | 1.05–1.1 GB; also QAD | same | can reason |
| Gemma 3 1B | 0.8 GB | Gemma terms | alternative |
| Qwen3.5 9B | 5.7 GB | Apache 2.0 | **control only**, can never ship |

The control was added later, to tell a bad test from a weak model. Not run: LFM3 in 8 bits, Qwen3.5 2B Q4_K_M, Qwen3 1.7B (none fits into the memory); reasoning in parts P, M, G and C.

## 2. Results

Right answers. X and N are judged by hand, passed and rejected answers alike: my automatic checks look for words and had let 2 to 7 wrong readings per model pass (today's Qwen 16 → 10). That correction was made after seeing the automatic scores; it lowers nearly every model. The listings carried no model names, except that I knew which answers came mostly from the control, from BotPsy with tools and from LFM3 with forced words. Bars: P both ≥ 54, X ≥ 33, N ≥ 18, M and G ≥ 27, clear ≥ 0.95.

| Model (4 bits unless said) | P: says who does what to whom, both of a pair (60) | X: unusual orders (36); in brackets: by automatic checks alone | N: letters in talks (20) | M: condition it acts on (30) | G: thing to category (30) | C: tells clear from unclear (0.5 = luck) | Memory MB |
|---|---|---|---|---|---|---|---|
| Qwen3.5 0.8B | 17 | 10 (16) | 4 | 18 | 20 | 0.68 | 779 |
| Qwen3.5 0.8B, 8 bits | 13 | 17 (20) | 5 | 20 | 22 | 0.60 | 1,045 |
| Qwen3.5 2B | 16 | 13 (16) | 6 | 20 | 26 | 0.62 | 1,380 ✗ |
| BotPsy 0.8B | 5 | 8 (10) | 2 | 13 | 19 | 0.73 | 772 |
| BotPsy 0.8B, 8 bits | 5 | 9 (14) | 1 | 13 | 19 | 0.71 | 1,040 |
| LFM2.5 1.2B | 17 | 8 (11) | 2 | 4 | 19 | 0.52 | 782 |
| LFM2.5 1.2B QAD | 16 | 11 (17) | 5 | 4 | 20 | 0.40 | 748 |
| LFM3 1.7B | 16 | 16 (21) | 6 | 14 | 23 | 0.69 | 1,194 ✗ |
| LFM3 1.7B QAD | 8 | 15 (18) | 8 | 17 | 22 | 0.75 | 1,146 ✗ |
| Gemma 3 1B | 13 | 9 (10) | 6 | 13 | 19 | 0.51 | 955 |
| *Qwen3.5 9B, control* | *40* | *27 (27)* | *15* | *not run* | *29* | *not run* | *5,895 ✗✗* |

✗ = does not fit beside the game (489 MB) within 1.6 GB. The two with 8 bits fit only if the reserve of 100 MB shrinks to about 70.

Chance in P is 15 of 60 if each answer were a coin; the yes-or-no answers lean so strongly to one side that few pairs are right.

| What was tried to get more out of the same model (part X, of 36) | Result |
|---|---|
| Reasoning, up to 384 tokens | Qwen 10 → 5, in 8 bits 17 → 8; BotPsy 8 → 7; LFM3 QAD 15 → 18. 23 to 47 seconds per answer instead of 3 to 8 (§5). Cut short, they copy the example ("forbid plastic bags from 2029") |
| Fields forced to be words of the message | Qwen 10 → 11, BotPsy 8 → 8, LFM2.5 QAD 11 → 9, LFM3 QAD 15 → 14 |
| Orders as tool calls | Qwen 10 → 7, BotPsy 8 → 5: invented sums, refusals ("I don't have a tool for passports"); LFM3 QAD 15 → 11. BotPsy with reasoning *and* tools, as it was made for: 9, at 16 seconds per answer on *four* threads (worst 27) |
| The model checks its own reading (0.5 = luck, useful from 0.85) | 0.70 to 0.83 (Qwen 2B best): a hint at most, no gate |
| Adapter trained by the AI session (part P only, it knows no other form) | 19 of 60 against 17 |

**Where the runs differ from the criteria.** Planned were reasoning budgets of 128 and 512 tokens on parts X and M for every model that can reason. Done: 384 only, on X (BotPsy also on N). That budget is used up in most answers, so this says what *cut short* reasoning does; longer would take still more time. Times were to be taken on an idle machine; the first ones were not, and are replaced in §5.

## 3. What goes wrong

- **Roles.** "Landlords who leave a flat empty pay its rent to the city" → landlords *receive* rent. "Copper for us" → we deliver copper.
- **The act.** Curfew → "the state takes over drones". "Import duty goes up" → "limit". Wrong here means wrong everywhere after.
- **Conditions** ("once petrol costs less") are found in 0 to 2 of 6 cases by the small models, 3 of 6 by the control.
- **Invention.** Sums when asked through tools ("1,000,000,000"), phrases copied from the examples ("plastic bags from 2029", worst in LFM3 *with* reasoning).
- **Direction.** Asked whether a measure makes its condition better or worse, most models say "worse" in 12 to 21 of 22 cases; true in 2. Condition and direction both right: 1 to 6 of 22.
- **Needless questions.** Left to decide, models call 10 to 16 of 16 clear orders unclear. Gemma does the opposite: 1, but it lets all 16 unclear ones pass.
- **Voice.** 12 sets of facts put into words: no invented number in any model, but wrong claims, read by hand with names visible: LFM2.5 QAD 2 of 12, BotPsy 3, LFM3 QAD 3 (and its own working shown in 4 more), Qwen 0.8B 4, control 1; bar: at most 1. One case (Laos) did not say clearly who "we" are, and all failed it. LFM2.5 is the nearest, but reports ("The speaker emphasizes …") instead of speaking ("We are losing 140 tanks every day"; Laos offers *us* the railway). The rule that checks numbers does not catch these. Only the control passes.

## 4. Which part contributes what

| Part | Seen |
|---|---|
| **Model** | 0.8B to 2B lie within about chance of each other. 9B is clearly better in every part run (pairs 40 against 17 of 60, letters 15 against 1–8 of 20) |
| **Quantisation** | Qwen 0.8B: 10 → 17 from 4 to 8 bits, for 270 MB more, yet 17 → 13 on pairs; BotPsy 8 → 9; LFM2.5 8 → 11 with the version trained for 4 bits. Plain 4 bits seem to cost something; not certain with so few cases |
| **Form** | The same untouched Qwen had 0 or 1 of 18 in the game's own form and 10 of 36 in a plain one. Forcing fields to be words of the message removes invention but not errors |
| **Training** (adapter of the AI session) | Pairs: 19 against 17 of 60. It taught form, not understanding, as that session itself concluded |
| **Reasoning** | Qwen 10 → 5 and 17 → 8, BotPsy 8 → 7, LFM3 15 → 18, at six to seven times the time. Not worth it here |
| **Rules** | Lost or invented words: catch 71 to 91% of wrong readings and flag 50 to 100% of right ones too. Useless as a gate |
| **Other kind of model** | Two small reading models that mark answers in the text (82M, 184M, untrained for this) find 5% and 32% of slots; generating models 32–58%. Untrained no help; trained, untested |
| **Simulation** | With perfect readings the old engine still gives absurd results (verified in code). With the new one a wrong *slot* gives a wrong law, but visibly |

## 5. Memory and speed

**Together, in the real game** (exported game of `claude/serene-bardeen-mcsj7w`, software drawing, no graphics card, four messages while playing Germany; memory counted as the processes' fair share, `research/ai/results/memory_game_with_qwen.txt`):

| | MB |
|---|---|
| Game alone, highest | 489 |
| Qwen3.5 0.8B, 4 bits, with adapter | 722 |
| **Both, highest at one moment** | **1,210** |
| Limit | 1,600 |

Left for a model with 100 MB kept back: about 1,010 MB. So the models marked ✗ below are out. The new core adds little (state 88 KB in the prototype, ≤ 2 MB planned); a long game and a loaded save were not measured.

**Time and memory of each model**, one after the other on a quiet machine, two threads, the game's settings, part X (`speed.py`, `results/speed.txt`):

| Model | First answer, s | Later ones, median / worst, s | Highest memory, MB | With the game (489), MB |
|---|---|---|---|---|
| Qwen3.5 0.8B | 5.2 | 3.7 / 4.0 | 755 | 1,244 |
| – reasoning 384 | 25.0 | 23.2 / 23.4 | 755 | 1,244 |
| Qwen3.5 0.8B, 8 bits | 7.1 | 4.3 / 5.0 | 1,020 | 1,509 |
| BotPsy 0.8B | 5.1 | 3.4 / 3.9 | 759 | 1,248 |
| – reasoning 384 | 27.1 | 22.6 / 22.7 | 717 | 1,206 |
| BotPsy 0.8B, 8 bits | 7.6 | 4.5 / 6.7 | 1,028 | 1,517 |
| LFM2.5 1.2B | 6.8 | 5.1 / 5.2 | 789 | 1,278 |
| LFM2.5 1.2B QAD | 11.4 | 6.4 / 10.1 | 754 | 1,243 |
| Gemma 3 1B | 8.2 | 4.7 / 5.5 | 954 | 1,443 |
| LFM3 1.7B QAD | 16.4 | 7.7 / 8.7 | 1,146 | 1,635 ✗ |
| – reasoning 384 | 60.0 | 47.0 / 51.3 | 1,146 | 1,635 ✗ |
| LFM3 1.7B | 10.9 | 6.4 / 12.3 | 1,199 | 1,688 ✗ |
| Qwen3.5 2B | 12.7 | 8.7 / 9.9 | 1,333 | 1,822 ✗ |

9 orders each, 4 with reasoning. The last column is a sum; only Qwen with its adapter was measured together with the game, and there the sum was right to 1 MB. LFM3 QAD is over by 35 MB only. These replace the earlier times, taken while other runs were going.

**Tokens per second on two threads**, this machine (Xeon, 2.1 GHz) with the instruction sets of older processors forced (`cpu.sh`); tokens per second, reading / writing:

| | AVX-512 | AVX2 (most PCs of the last ten years) | AVX | SSE4.2 (older and many cheap processors) | nothing newer than SSE2 |
|---|---|---|---|---|---|
| Qwen3.5 0.8B, 4 bits | 225 / 20 | 141 / 18 | 81 / 16 | 18 / 10 | 5 / 3 |
| Qwen3.5 0.8B, 8 bits | 192 / 27 | 91 / 14 | 60 / 12 | – | – |
| LFM2.5 1.2B QAD | 135 / 27 | 63 / 16 | 29 / 13 | 22 / 13 | – |
| LFM3 1.7B | 124 / 12 | 61 / 11 | – | – | – |

One run each, – = not run. An order needs about 40 to 100 written tokens: 3 to 8 seconds here, see above. In the game half the answers came within 4.6 s, the slowest took 15 s. With SSE4.2 alone, an answer takes about twice as long and the first reading of the instructions some half a minute **[estimate]**; below that a model is unusable. One more reason for a complete game without one. A real old PC also has slower memory: **not tested**.

## 6. What I proposed (not approved)

**The game must be complete without a model. The model saves typing; it is never the only way, and never the last word.**

```
player's words ──► reader (model): fills slots with words of the message ──► plain checks: numbers, unless / only if / until, both sides of a deal
                                                                                   │
   form without model ───────────────► slots ◄── one click per slot to mend ───────┘
                                         │
                     view.ontology: words → bases, groups, acts, places          (search in lists, small network of today, no free text)
                                         │
                     view.draft: counted, four answers, questions                (engine only)
                                         │
                     law as the game understood it, in plain words ── player confirms ──► command.propose
facts ──► voice: sentences written by hand with gaps, several per mood; no model
```

| Task | Who | Why |
|---|---|---|
| Find who, what, how much, when, unless | model, then player | The best it can do here, and a wrong slot is visible and cheap to mend |
| Which act (give, tax, forbid …) | model proposes, shown as the first slot | Often wrong; decides everything |
| Which base or group is meant | engine's lists, model only picks among few | A closed list cannot be invented |
| Direction, size, winners, losers, cost | **engine** | Models say "worse" almost always |
| Is something unclear? | **engine**: only if a slot is empty that the calculation needs, or two readings give clearly different results | Models would question nearly every clear case |
| Value of an offer, consent, counter-offer | **engine** (`research/talks`) | |
| Terms and argument in a letter | model, then shown before sending | |
| Voice of ministers, parties, states | **engine**: written sentences with gaps, chosen by character, mood and what was said before | Small models invent claims and have no character; numbers alone can be checked, claims cannot |
| Ideas for laws | engine composes from acts, bases, groups; model may word them | Fits the country; models gave poor ideas |

**Which model in that place?** Not chosen, as asked. What the results say: LFM3 and Qwen3.5 2B are out by memory; BotPsy gives no gain over its parent, even used as it was made to be; LFM2.5 is no better and its licence has strings. Qwen3.5 0.8B stays the yardstick, in 8 bits if its lead (17 against 10) holds on new messages and the sum is measured in the real game. None deserves to act unasked.

**Is this the best there is? Not shown.** It is the choice that loses least if models stay weak. What was *not* tried, and could beat it:

| Not tried | Why it might matter |
|---|---|
| A reader of rules and word lists, without any model, on the same 36 orders | The missing baseline: nobody knows yet what the model adds |
| A small tagger (80–200 MB) **trained** for these slots | Cannot invent, quick, leaves 800 MB free. Untrained ones failed, which says little |
| One short question per slot instead of the whole form at once | Small models do better with small questions; the pairs speak against it |
| Several readings, and asking only where they differ | Would mark doubtful slots; costs two to three times the time |
| Training a model for the new form, or LFM3 and LFM2.5 at all | No training was allowed here; see below |
| Players using the form | Whether mending a slot is really quick is a guess |

**Why not wait for a better model?** Since a better one fits in the same place: it changes how often the player has to mend a slot, nothing else. The interface stays.

**Reading back.** The law is shown as a sentence built from the slots, never as the model's own words. So what the player confirms is exactly what will be calculated.

### A training experiment I proposed (not approved)
Train for the new, size-free reading, with the sentence types found here (who gives and who gets, exceptions, later conditions, changes to a draft). Stop rule fixed before: 2,000 examples, one pass, one evening of this machine; new unseen messages, written first. Continue only if at least 80% of messages need no mending (today 10 to 17 of 36 are right as they come) and wrong readings without any visible sign stay below 3%. Otherwise the form stays the main way, and the model an aid.

## 7. Limits of this evaluation

- Small sets (20 to 60 per part). Differences below about 7 of 30 may be chance. One person wrote the cases, the gold answers and the verdicts; prompts are mine, the same for all models, not tuned for any.
- All in English, by someone who writes carefully. Real players make typing errors and mix languages.
- Linux, four cores of a server processor, no graphics card. **Windows, macOS, ARM and a really weak PC were not tested.** The release of llama.cpp has libraries for old processors; that they run well there is an assumption.
- The messages in `research/ai` are seen from now on. New ones are needed for every decision.
