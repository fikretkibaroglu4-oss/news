# Development

## The loop

| When | Command | What it covers |
|---|---|---|
| While working | `tools/check.py --fast` | content, compiling, the quick tests |
| On one subject | `tools/check.py world` or `tools/check.py rival goals` | a suite, or tests whose name matches |
| Before a commit | `tools/check.py` | all tests, 196 countries, every screen, keyboard |
| Before a release | `tools/check.py --full` | the same, plus the balance of the game |
| After a change to a screen | `tools/shots.sh OUT`, `tools/shots.sh OUT office` | pictures to look at |
| After a change to speed | `tools/bench.sh` | timings |

GitHub runs `--full` on every push. The commands need Godot 4.8 as `godot` on the PATH, or its path in `GODOT`, and Python 3.

## Tests

- `game/tests/suites/*.gd`, one file per subject. A suite extends `TestCase` and every function that starts with `test_` runs by itself: no list to keep.
- Any engine or script error fails the test that caused it, even if every check in it passed.
- `tools/check.py` counts the tests that exist and the tests that reported. A crash or a hang therefore fails the run. Each process has its own user folder, so tests cannot touch each other or your saves.
- A slow test goes into `HEAVY` in `tools/check.py`. It then has a process of its own and `--fast` skips it.
- A bug gets a test that fails first, in the suite of its subject.

## Content

`tools/lint.py` reads the JSON files without starting the game and finds: names that do not exist, effects no code understands, lasting effects without an end, events nothing leads to, missing icons, and texts that break the house style (straight quotes, dashes, exclamation marks, missing full stops, length). It learns the effects and blanks from the code, so it needs no upkeep.

## Balance

`game/tests/balance.gd` plays eight countries, three games each, for five years in seven ways. `tools/check.py --full` fails if the share of elections won leaves these limits:

| Way of playing | Allowed | What it guards against |
|---|---|---|
| `idle`, no decisions | 0 to 30% | a game that plays itself |
| `protest`, the same gesture everywhere | 0 to 30% | free approval |
| `random` | 15 to 60% | choices without weight, or hopeless odds |
| `approval`, whatever pleases most today | 0 to 60% | popularity without a price |
| `sensible`, goals and the next vote in mind | 60 to 97% | an unfair game |
| `delegate`, everything left to the ministers | 5 to 45% | delegation that beats deciding |
| `advised`, the ministers' proposals taken as they come | 40 to 88% | advice that is useless, or that plays the game |

`-- FRA KEN` plays chosen countries and prints their figures. These players are programs. They show that no simple trick wins. They cannot show that the game is enjoyable: only people can.

## Saves

`Sim.STATE_VERSION` goes up when the state changes shape. Then: add a step to `Saves._migrate`, and keep a file written by the last release in `game/tests/saves/`. The test opens each one and plays on for two years.

`game/tests/fingerprint.gd` prints one hash per game. Equal output before and after proves that a refactor changed nothing.

## The reader of written decisions

`game/app/reader.gd` runs a small network (3.9 MB with its word list) that finds the subject of a sentence (103 subjects) and the kind of a question (11 kinds). Rules read direction, size, conditions and country. It works without a connection. The simulation only receives the structured decision, so saves and replays do not depend on the network.

To teach it something new: add phrases to `tools/ai/phrases.txt`, run `tools/ai/build.py`, then `tools/check.py screens`. `game/tests/decisions.txt` holds sentences that are **never** trained on. Add a sentence there when the reader gets one wrong, and its like (not itself) to the phrases.

`game/tests/blind.txt` holds 65 orders and 55 questions that nothing was ever tuned for. `tests/blind.gd` measures them. Do not add their like to the phrases: a list that has been tuned for measures nothing.

| Network | Size | Blind orders | Blind questions | Written tests (101, 62, 62, 110) |
|---|---|---|---|---|
| before | 1.3 MB | not measured | not measured | 100 of 110 in the last list, 38 of 56 kinds |
| shipped | 3.9 MB | 53 of 65 | 43 of 55 | 98, 61, 60, 100, kinds 56 of 56 |
| twice as large, tried and dropped | 8 MB | 56 of 65 | 43 of 55 | 98, 62, 59, 102, kinds 56 of 56 |

Inside the game, with its rules, the larger one read 55 orders and 43 questions against 53 and 43, and took 7.4 ms a sentence against 4.4. Chance alone could explain that, so the size was not worth it.

## Advice

`game/data/content/needs.json` holds, for every decision, the problems it answers, and for every problem its signs. A new decision needs an entry there; `tools/lint.py` says so if it is missing. `only` means the decision is for that problem and nothing else, `grave` that it needs a serious one. `tools/data/circumstances.py` downloads the starting figures.

`tests/suites/needs.gd` checks in all 196 countries that nothing is proposed without a reason in the country.

## Online sources

Topics, sources and addresses are data: `game/data/sources.json`. A new topic or a source with a familiar format needs no code. Rules: https only, one host per source, no redirects, no key, nothing sent but country and topic.

A source is asked only if `tested` holds a date. It gets one when `tests/live.gd` has read real figures from it through the game's own code:

`godot --headless --path game -s res://tests/live.gd -- un parline bank`

| Source | State in Alpha 1.0 |
|---|---|
| UN Global SDG Database, Inter-Parliamentary Union, World Bank | tested, on |
| IMF | refuses the game's requests (403), off |
| WHO, ILO, UNHCR, Eurostat, US Federal Register, US Treasury | could not be reached from where the game is built, untested, off |

Lookups that fail, time out or hold no figure say so and show none. `tests/ui.gd` and `tests/suites/advisor.gd` play these cases without a connection.

## Order of a change

1. Content and simulation first, with a test. 2. Then the screen. 3. `tools/check.py`, and look at the pictures. 4. A line in `docs/decisions.md` if a choice was made, and `docs/progress.md` if the state of the project changed.
