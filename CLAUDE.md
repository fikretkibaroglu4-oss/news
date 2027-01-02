# Statecraft: what every session needs to know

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

Every continuation document written from now on carries this section, so that a session that reads only that document has it too.

## Standing rules from before
The owner's earlier rules still hold (honest judgement, no failure filed as "reasonable rate", what the language model is for, never train on `ideas.txt` or `strange.txt`, 1.6 GB for game and AI together). They are in the `CLAUDE.md` of the earlier AI branch: `git show origin/claude/serene-bardeen-mcsj7w:CLAUDE.md`.

## Where to start
- AI: `docs/review/continue-ai.md`, then `docs/ai-research.md`. Simulation: `docs/review/continue-simulation.md`. Between the two sessions: `docs/coordination-ai.md` and `docs/coordination-sim.md`.
