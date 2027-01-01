# AI work: start here

`CLAUDE.md` holds the vision, the requirements and the rules. This page: where things stand and what to do next. Branch `claude/serene-bardeen-mcsj7w`.
Open only when needed: [custom-laws-audit.md](custom-laws-audit.md) (engine faults, data, proposed architecture), [tools/mind/README.md](../tools/mind/README.md) (model results, training, repeating tests),
[ai-interface.md](ai-interface.md) (what today's code exchanges, and which files belong to which session).

## State
Players can write laws, change and end them, negotiate with governments, and answer events in their own words. The code and pages exist. **It is not good enough to play:**
- **The model** (Qwen3.5 0.8B, 4 bits, with our adapter) gets 9 or 10 of 18 unusual messages right from step 400 to the end (run finished, all checkpoints kept). The untouched model gets 0, or 1 with examples. Training mostly taught it to express what it
  already understood; nothing shows that it understands more. More training on this data does not help.
- **The engine** gives absurd results even for perfect readings: quantities are the same in every country, effects are points for words, and one number stands for whether a law is possible, affordable, liked and passes.

## Waiting for the owner
The architecture in the audit, section 3: the model says what something is, the engine says how much of it there is and what follows, and a player's law becomes an instrument like any other in the main simulation.
It fits the proposal of the simulation session (`docs/simulation-audit.md` on `claude/funny-darwin-ttd27g`), which waits as well. **Build neither before the owner agrees.**

## Unresolved
- Model: loses or swaps who gives and who gets; drops conditions and numbers without a word; gives poor reasons and ideas.
- Some drafts end in nothing: no law, no question (the pardon for the museum thieves, final adapter). A dead end.
- A term in talks that the engine does not know vanishes silently, so a deal can lose what the player offered.
- The model still picks size words ("few", "tiny") that decide money and people. This has to go, from the code and from the training data.
- Memory of the present version is **not measured**; the limit is 1.6 GB. `tools/memory.sh` measures it, but its player (`game/tests/memory_player.gd`) still writes the old kind of orders: it has to write laws (`Draft.law`) and talks (`Talks.send`).
- A whole law takes 4 to 11 seconds, because it needs two to seven answers. Windows, macOS and weak computers are untested.
- Pages were never looked at with the real model. The full test suite and `tools/check.py` have not run since the simulation's new economy was merged in.
- The model is not packed with the game: `tools/mind/get.sh`, which `tools/memory.sh` names, does not exist, and `tools/release.sh` leaves the model out.

## Next
1. Test `qvac/botpsy-0.8b`, named by the owner, before any more training. Nothing about it is checked: that it exists under this name, licence, format, whether it can be reached from here (Hugging Face is not an allowed host).
   Same pipeline and settings: `strange.txt` in the modes `plain` and `shown`, `pairs.py`, memory, times; compare with the untouched Qwen. Our adapter fits Qwen only.
2. Measure memory and speed of game and model together.
3. Get the owner's decision on the architecture, then build in the order given there. Check with `trace.gd … given`: every fault in the audit's table must be gone.
4. New training targets for the better model: no sizes; pairs of sentences that differ only in who gives and who gets; more unusual laws and talks; more statement pairs to tell understanding from form.
   One idea to test: let the model check its own draft with yes/no questions.
5. Then parties and ministers in the player's words, packaging, and last of all the locked test, once.
