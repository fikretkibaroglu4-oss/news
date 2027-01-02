# AI: evaluation and recommended approach

**Answer first.** None of the models that fit into 1.6 GB understands unusual orders well enough to act on its own: the best that leaves room for the game reads 17 of 36 rightly, the bar is 33. Neither double the size, nor reasoning, nor more bits, nor tool calls closes that gap. A control of 9B, far too big to ship, reads 27: so the cases can be understood, size does matter, and even ten times the memory would not clear the bar. So no model is chosen here as *the* mind of the game. The game must be complete without one; a small model may fill in slots that the player checks.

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

The control was added later, to tell a bad test from a weak model. Not run: LFM3 in 8 bits, Qwen3.5 2B Q4_K_M, Qwen3 1.7B (none fits into the memory); Qwen3.5 0.8B with reasoning; reasoning in parts P, M, G.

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
| Reasoning, up to 384 tokens | BotPsy 8 → 7, LFM3 QAD 15 → 18; 26 and 52 seconds per answer instead of 5 and 8 |
| Fields forced to be words of the message | Qwen 10 → 11, BotPsy 8 → 8, LFM2.5 QAD 11 → 9, LFM3 QAD 15 → 14 |
| Orders as tool calls | Qwen 10 → 7, BotPsy 8 → 5: invented sums, refusals ("I don't have a tool for passports") ; LFM3 QAD 15 → L3T. BotPsy with reasoning *and* tools, as it was made for: BTT |
| The model checks its own reading (0.5 = luck, useful from 0.85) | 0.70 to 0.83 (Qwen 2B best): a hint at most, no gate |
| Adapter trained by the AI session (part P only, it knows no other form) | 19 of 60 against 17 |

## 3. What goes wrong

- **Roles.** "Landlords who leave a flat empty pay its rent to the city" → landlords *receive* rent. "Copper for us" → we deliver copper.
- **The act.** Curfew → "the state takes over drones". "Import duty goes up" → "limit". Wrong here means wrong everywhere after.
- **Conditions** ("once petrol costs less") are found in 0 to 2 of 6 cases by the small models, 3 of 6 by the control.
- **Invention.** Sums when asked through tools ("1,000,000,000"), phrases copied from the examples ("plastic bags from 2029", worst in LFM3 *with* reasoning).
- **Direction.** Asked whether a measure makes its condition better or worse, models say "worse" nearly always: 1 to 6 of 22 right.
- **Needless questions.** At a limit that lets no unclear order through, 10 to 16 of 16 clear ones would be questioned.
- **Voice.** 12 sets of facts put into words: no invented number in any model, but the small ones invent or turn claims around or say nothing of use in several of 12 ("We are losing 140 tanks every day"; Laos offers *us* the railway), and no character. The rule that checks numbers does not catch these. The control does it well.

## 4. Which part contributes what

| Part | Seen |
|---|---|
| **Model** | 0.8B to 2B lie within about chance of each other. 9B is clearly better in every part run (pairs 40 against 17 of 60, letters 15 against 4–8 of 20) |
| **Quantisation** | Qwen 0.8B: 10 → 17 from 4 to 8 bits, for 270 MB more, yet 17 → 13 on pairs; BotPsy 8 → 9; LFM2.5 8 → 11 with the version trained for 4 bits. Plain 4 bits seem to cost something; not certain with so few cases |
| **Form** | The same untouched Qwen had 0 or 1 of 18 in the game's own form and 10 of 36 in a plain one. Forcing fields to be words of the message removes invention but not errors |
| **Training** (adapter of the AI session) | Pairs: 19 against 17 of 60. It taught form, not understanding, as that session itself concluded |
| **Reasoning** | LFM3 15 → 18, BotPsy 8 → 7, at five to six times the time. Not worth it here |
| **Rules** | Lost or invented words: catch nearly all wrong readings and flag most right ones too. Useless as a gate |
| **Other kind of model** | Two small reading models that mark answers in the text (82M, 184M, untrained for this) find 5% and 32% of slots; generating models 32–58%. Untrained no help; trained, untested |
| **Simulation** | With perfect readings the old engine still gives absurd results (verified in code). With the new one a wrong *slot* gives a wrong law, but visibly |
