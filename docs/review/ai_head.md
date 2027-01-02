# AI: evaluation and recommended approach

**Answer first.** None of the models that fit into 1.6 GB understands unusual orders well enough to act on its own: the best reads 21 of 36 rightly, the bar is 33. Neither double the size, nor reasoning, nor more bits, nor tool calls, nor the trained adapter closes that gap. CONTROL_SENTENCE So no model is chosen here as *the* mind of the game. The game must be complete without one; a small model may fill in slots that the player checks.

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

Not run: LFM3 in 8 bits, Qwen3.5 2B Q4_K_M, Qwen3 1.7B (none fits into the memory).

## 2. Results

Right answers; X and N after hand checks. Bars: P both ≥ 54, X ≥ 33, N ≥ 18, M and G ≥ 27, clear ≥ 0.95.

| Model (4 bits unless said) | P: says who does what to whom, both of a pair (60) | X: unusual orders (36) | N: letters in talks (20) | M: condition it acts on (30) | G: thing to category (30) | C: tells clear from unclear (0.5 = luck) | Memory MB |
|---|---|---|---|---|---|---|---|
MAIN_ROWS

Chance in P is 15 of 60 if each answer were a coin; the yes-or-no answers lean so strongly to one side that few pairs are right.

| What was tried to get more out of the same model (part X, of 36) | Result |
|---|---|
TRY_ROWS

## 3. What goes wrong

- **Roles.** "Landlords who leave a flat empty pay its rent to the city" → landlords *receive* rent. "Copper for us" → we deliver copper.
- **The act.** Curfew → "the state takes over drones". "Import duty goes up" → "limit". Wrong here means wrong everywhere after.
- **Conditions** ("once petrol costs less", "for every book") are found in 0 to 2 of 6 cases, by every model.
- **Invention.** Sums when asked through tools ("1,000,000,000"), phrases copied from the examples ("plastic bags from 2029", worst in LFM3 *with* reasoning).
- **Direction.** Asked whether a measure makes its condition better or worse, models say "worse" nearly always: 1 to 6 of 22 right.
- **Needless questions.** At a limit that lets no unclear order through, 10 to 16 of 16 clear ones would be questioned.
- **Voice.** 12 sets of facts put into words: no invented number in any model, but invented or turned-around claims in 2 to 5 of 12 ("We are losing 140 tanks every day"; Laos offers *us* the railway), and no character. The rule that checks numbers does not catch these.

## 4. Which part contributes what

| Part | Seen |
|---|---|
| **Model** | 0.8B, 1.2B, 1.7B, 2B lie within chance of each other on orders. CONTROL_ROW |
| **Quantisation** | Qwen 0.8B: 17 → 21 from 4 to 8 bits, for 270 MB more; BotPsy 13 → 14; LFM2.5 11 → 18 with the version trained for 4 bits. Each within chance alone; together they suggest that plain 4 bits cost a little |
| **Form** | The same untouched Qwen had 0 or 1 of 18 in the game's own form and 17 of 36 in a plain one. Forcing fields to be words of the message removes invention but not errors |
| **Training** (adapter of the AI session) | Pairs: 19 against 17 of 60. It taught form, not understanding, as that session itself concluded |
| **Reasoning** | LFM3 19 → 20, BotPsy 13 → 10, at five times the time. Not worth it here |
| **Rules** | Lost or invented words: catch nearly all wrong readings and flag most right ones too. Useless as a gate |
| **Other kind of model** | Two small reading models that mark answers in the text (82M, 184M, untrained for this) find 5% and 32% of slots; generating models 32–58%. Untrained no help; trained, untested |
| **Simulation** | With perfect readings the old engine still gives absurd results (verified in code). With the new one a wrong *slot* gives a wrong law, but visibly |
