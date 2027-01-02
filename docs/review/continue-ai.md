# For the AI session: start here

Wait for the owner's approval. Then read, in this order: `CLAUDE.md`, [ai.md](ai.md), [roadmap.md](roadmap.md) (your column), [architecture.md](architecture.md) §4 and §9; [findings.md](findings.md) only when needed. Work on your own new branch from `claude/serene-bardeen-mcsj7w`. Keep the pages, `mind.gd` and the tools there; the sizes and effects in `made.gd` go.

**First**: stage 0 with the simulation session, then A1.
1. `contract/`: schema of `reading` and 30 recorded examples. `research/law/law.py` shows what the engine does with one.
2. A1, the page on which a law can be made by hand, without any model. It is the safety net for everything after it, and the place where wrong readings are mended.
3. Only then A2. Use `research/ai/run.py` and `score.py` as they are; write **new** unseen messages for each decision, since those in `research/ai` are seen now. Never look at `game/tests/ideas.txt`.

**Traps already found** (each cost time here)
- Plain rules that look for lost or invented words flag half to all of the right readings too (`checks.py`). Not a gate.
- Examples in the prompt leak into answers of small models ("their guides train our mountain rescue").
- Asked whether a measure makes something better or worse, models say "worse" nearly always. Never ask a model for direction or size.
- A list of yes/no questions looks good when counted one by one. Count both members of a pair.
- `tools/memory.sh` adds up every `llama-server` on the machine. Stop others first.
- The evaluation server must run with `--jinja`, `-cram 0`, `--no-repack`, or memory figures mean nothing.

- Checks that look for words pass turned-around meanings. Judge passed answers by hand as well (`accepted.py`), not only rejected ones (`judge.py`).
- Orders as tool calls make small models refuse and invent sums.

**Commands**: `python3 research/ai/run.py SERVER_DIR MODEL.gguf OUT.json [PXMGCNVT] [--budget N] [--threads 2] [--spans] [--lora F]`; `python3 research/ai/score.py OUT.json… --verdicts research/ai/results/verdicts.json`; `slots.py`, `selfcheck.py`, `checks.py` explain themselves in their first lines.
