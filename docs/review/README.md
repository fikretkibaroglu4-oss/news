# Independent architecture review, January 2027

For the owner's decision. Nothing of this is in the game; no branch was merged; nothing was published.

**In short**
- **AI: no model that fits understands unusual orders well enough** (8 to 17 of 36 right, needed 33; a far too big control got 27, so the test or form has a share in it). BotPsy brings no gain, LFM3 and Qwen 2B do not fit into 1.6 GB. So the game must be complete without a model; one may fill in a form that the player checks, and never decides size, direction or consent.
- **Memory holds**: game and small model together peaked at 1,210 of 1,600 MB, on Linux.
- **Simulation: new core, same shell.** Repairing the old one cannot work, because every event, policy and foreign government is written as "this figure, that much, so many months". Map, look, data tools, saves and tests stay.
- **One chain for all 196 countries**: a law in force → money, staff, rules → services → how people live → money, opinion, politics → governments. Nothing may skip a step.
- **It was tried**, in throwaway prototypes outside the game: problems matter, laws cost and help differently in each country, repeating changes nothing, neglect hurts years later, governments choose differently, a month for all countries takes 34 to 47 ms, no artificial limits are needed.
- **It is not realistic yet.** Started in 2000, it explains 10% of how differently countries really developed until 2018; a plain rule explains 13%, both together 17%. The game can be consistent and instructive, not a forecast.

| Read | For |
|---|---|
| [architecture.md](architecture.md) | the proposal: parts, data, interfaces, examples, what I changed after attacking it |
| [ai.md](ai.md) | models compared, memory, speed, recommended approach |
| [findings.md](findings.md) | what of the earlier findings holds, new ones, sources |
| [roadmap.md](roadmap.md) | stages with checks, who owns what, risks, dropped alternatives |
| [continue-simulation.md](continue-simulation.md), [continue-ai.md](continue-ai.md) | first page for each future session |
| `research/core`, `research/law`, `research/data`, `research/ai` | prototypes, tests, raw results, all repeatable |

## Decisions for the owner
1. New core with the same shell: yes or no. Smallest step that proves it: stage 0 and S1.
2. AI proposes, the player checks, and a page without AI can do everything: yes or no.
3. Old saves of Alpha 1.0 end with this version.
4. V-Party: may we ask V-Dem about the licence?
5. Whether a small training run for the new reading format may be tried (see [ai.md](ai.md)), with a fixed end.

## Asked for, and where it is

| Asked | Where | State |
|---|---|---|
| Judge earlier findings independently | findings | done; numbers of F3–F5, F14 checked in code, not all run again |
| Repair, rewrite or rebuild; keep, change, remove | architecture §1 | done |
| Economy, society, politics, elections, governments, diplomacy, military, organisations, events | architecture §5–8 | economy, conditions, opinion, elections, governments: designed and partly tried. **Organisations, war, states without elections, situations: designed only.** Talks: small trial |
| Data, ownership, interfaces, policy execution | architecture §3, 4, 9 | done; counting tried in 163 countries |
| Gameplay examples | architecture §10 | all from runs |
| Models, reasoning, quantisation, clarification, negotiation | ai | done for models that could fit; see limits there |
| Memory and speed | ai §5, architecture §11 | measured on Linux without graphics card, game and model together. **Windows, macOS and a really weak PC: not tested** |
| Interface and use | architecture §13 | from screenshots and code; no test with players |
| Roadmap, contracts, risks, alternatives | roadmap | done |
| Challenge own architecture | architecture §14 | done, design changed in six places |

**Marks used**: *verified, observed, estimate, assumption, untested*; in the architecture **[run] [data] [est] [open]**.
