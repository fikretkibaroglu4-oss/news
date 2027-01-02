# Open experiments and limitations

State of 2 January 2027. Nothing here has been done unless it says so. **▲ = needs the owner's approval first.**

## Corrections to my own claims, found on the last reading

| I wrote | True is |
|---|---|
| No artificial limits are needed | **Wrong.** `research/core/core.gd` has written limits: debt is cut to 65% at a fixed level, growth by catching up, interest, inflation in the debt sum and cuts by lenders are all bounded. Some stand for real things, none is derived |
| The strength of all loops is below 1 | Only the links between conditions were measured. **Money and debt were left out**, and that is where the runaway happened |
| No senseless value in 60 years | The check left out income, poverty and housing, allowed any distance up to 6 on the `z` scale (my choice), and used one kind of shock |
| Repeating a law changes nothing | True, but the prototype cannot expand a law at all. Nothing is known about expansion |
| Solving problems helps | Shown for four countries, all conditions set to perfect at once. Single problems were not tried |
| Money is counted exactly | The prototype keeps shares of output relative to the start, not double entry |
| The possible gain follows need | For 8 of 12 instruments, partly through the shape of the equation |

## Simulation: still to be tried

| What | Why |
|---|---|
| The checks of [s1-acceptance.md](s1-acceptance.md): expansion, split, single problems, loops with money, half steps, sensitivity | None has been run |
| Fit links inside countries over time; replay other spans (2000–2010, 2010–2019) and starts | Links explain 4% of real differences, 10% with catching up, a plain rule 13%. Child deaths, homicides and clean water fit worst |
| Debt falls by about 25 points in 60 quiet years | No cause known |
| Curfew and free press are chosen too often; forecasts make governments alike | Losers and beliefs are stand-ins |
| Real cost of real programmes | The law prototype was never compared with published costs; school meals by country were blocked |
| Size of "more police, less violence" | Sign only, the papers were blocked |
| Opinion, parties, votes, elections; states without elections | Designed. Party positions alone put most votes near half |
| Prices, jobs, trade between pairs of countries | Designed; trade data blocked (`www.cepii.fr`) |
| Organisations, treaties, war, situations | Designed only. Talks were tried on 1,500 offers, armies only at their start |
| Regions, faiths, ethnic groups | Left out for lack of data. Decides politics in many states: a real gap |
| Same game on different platforms (`exp`, `log`) | Untested |
| ▲ Ask V-Dem about the licence of V-Party | Owner has not decided. Its raw data are not in the repository; do not add or ship them |

## AI: still to be tried

The evaluation so far is a **preliminary study**. Its 9B control missed the bar as well, so the test itself is partly at fault.

| What | Why |
|---|---|
| **Is the test fair?** Control with reasoning, other wordings, one question at a time; a second person judging without names; can a careful reader get all of it right? | Until this is known, no result says "models cannot" |
| No model at all: rules, grammar, word lists | The missing baseline |
| One small question per field; several readings compared; model chooses among candidates made by the engine | Cheap, no training |
| Propose, look at the consequences, revise (several turns with the engine) | Everything so far was one shot |
| Ready-made small models for entailment, tagging, similarity, ranking | Two question-answering models were tried, no others |
| Reasoning with 128, 512 and unlimited tokens; on all parts | Only 384, mostly on X; the budget ran out in most answers |
| Examples picked to fit the message | Fixed examples leak into answers |
| Models between 2B and 9B as controls | Where does understanding begin? Qwen3.5 4B was not obtained; LFM2.5 8-bit, LFM3 8-bit, Qwen3.5 2B Q4_K_M, Qwen3 1.7B were fetched but not run |
| Memory of the game (489 MB) and loading the model only when needed | LFM3 QAD is over by 35 MB only. Less game, more model |
| Intelligence without language: governments, parties, rivals that plan, remember and react | Hardly looked at, perhaps the larger part of the question |
| Negotiation and argument over many rounds, characters with memory, events | 20 single letters and 12 speeches were tried |
| Whether players find filling in and mending slots bearable | A guess |
| Typing errors, other languages, short or angry messages | All cases are careful English |
| ▲ Any training: a small tagger, an adapter for another form or model | Not approved |

## Not measured anywhere

- Windows, macOS, ARM, a really weak PC, a real screen with a graphics driver. Older processors were only imitated by instruction set.
- Memory of game and model **together**: only Qwen3.5 0.8B, 4 bits, with adapter, 1.5 minutes. All other totals are sums. Long games, loaded saves, and the new core are missing.
- Any judgement by players.

## Limits of the evidence

- I wrote the AI cases, the gold answers, the prompts and the verdicts. For the control, the tool runs, LFM3 with forced words, the Qwen reasoning runs and all speeches I knew the model.
- After seeing automatic scores I added hand judgement of accepted answers. It lowered most models, the control not.
- 36 orders: differences of a few are chance. 8 bits against 4 bits (17 to 10; 8 orders only right in 8 bits, 1 only in 4) is suggestive, one of many comparisons, and reversed on pairs (13 to 17).
- All messages in `research/ai` are spent. New ones are needed for every decision.
- The same person designed, built and judged the simulation prototype.
- Blocked hosts: `www.cepii.fr`, `ghoapi.azureedge.net`, `www.parlgov.org`, `docs.wfp.org`, `eml.berkeley.edu`, `crim.sas.upenn.edu`.
