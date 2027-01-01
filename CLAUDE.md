# Statecraft: what every session needs to know

## How to judge the work (asked for by the owner, applies to every review and report)
- Be brutally honest about the quality of everything, your own work first. Name problems plainly, do not soften them, do not inflate ratings.
- Judge the game by how well it delivers what it is for: a government simulation where the player's own ideas have believable consequences, in any
  country. Passing tests, benchmark scores and amount of code are not quality.
- Show failures with the successes. Say what was measured, on what, and what was not. A check that only looks at form says nothing about meaning.

## Permanent principle: no failure is acceptable (every system, every interaction)
- 17 of 18 is not good enough. A player does not care how much works if the one thing they wanted did not. No success rate is a reason to stop.
- Trace every failure to its cause and fix it there. Write down what is not fixed yet; never file it under "reasonable rate".
- Never reach a perfect number on paper: no hardcoding, no rules for known test cases, no easier tests, no picked examples. What counts is what happens
  to a real player.
- Where something really cannot be understood or is not supported, the player gets a clear question or an easy way to correct it. Never a silent wrong
  result, never a dead end.
- A question is no way out of poor understanding. If a reasonable person could tell from the context what is meant, asking is a failure like a wrong
  reading. Benchmarks count needless questions as failures, in a column of their own.

## What the owner wants from the language model
- It is part of play, not a chatbot, and does not repeat Insights. It understands what players write: own laws, talks, answers to events.
- It says what something is and how it relates to other things. It never supplies facts or quantities (sizes of groups, markets, costs): the simulation
  works those out from the country's data and stated assumptions, with a range where data is thin.
- No exceptions for single examples. No list that every activity or group must be on.
- Real understanding, not extraction, repetition or a better classifier. It asks when unsure. Nothing wrong is presented with confidence.
- One simulation: player-written laws use the same mechanics as prepared decisions. Whether something is possible, whether the state can afford it, whether
  people like it and whether it passes parliament are four separate things that influence each other.
- Game and model together stay under 1.6 GB of memory (limit set by the owner on 1 January 2027), on the processor of a weak computer. Quality before quantity, in training data as well.

## Never
- Train on, or write rules for, `game/tests/ideas.txt` (locked final test) or `game/tests/strange.txt` (diagnostic set). Do not run ideas.txt to tune.
- Release Alpha 1.1 before the owner says so.

## Where things are written down
- `docs/alpha-1.1-plan.md` the plan; `docs/ai-interface.md` what the model and the simulation exchange; `docs/custom-laws-audit.md` confirmed faults of
  player-written laws and talks, results of each model version, and the proposed architecture; `docs/development.md` how to build and check.
