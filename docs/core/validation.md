# Data nobody may look at, and the book of who looked when

Written 2 January 2027, before any work of the second milestone. Reason: in S1 the replay 2000 to 2019 was seen, and then the core was changed. It can no longer tell whether the core is right, only whether a change breaks something.

| Set | What | May be used for | State |
|---|---|---|---|
| **Open** | 1990 to 2019, two countries in three | measuring, comparing, changing the core, as often as needed | used |
| **Check** | 2000 to 2019, the third country in three (`sealed.py`, drawn by a hash of the code, not by me) | judging *new* mechanisms measured on the open countries. S1 saw these countries in sums and lists, so this is not clean for births, deaths, growth, debt; it is clean for prices, banks, adoption, reactions of governments | each look is written below |
| **Sealed A** | everything after 2019, all countries | once, at the end of this milestone, with the core frozen and the commit written down first. Known beforehand: the *levels* of 2024 and 2025 are where the game starts; nobody compared them with 2019 | closed |
| **Sealed B** | before 1990: growth, births, deaths, schooling, debt | not in this milestone. Growth and investment since 1970 lie in `raw.json.gz`; only investment is read, to add up machines. The rest is not even downloaded | closed |
| **Future** | what will be published about 2026 to 2030 | forecasts of the frozen core are committed now (`docs/core/forecasts-2027.json`) and compared by whoever comes later | to be written |

Rules:
1. Scripts that measure read through `sealed.open_at`, which refuses a sealed year or a check country unless the call says why; refusals stop the script.
2. A result from Check or Sealed A is never a reason to change a number. If it shows a fault, the cause is looked for in the open set, and the result stays in the table with its first value.
3. Simple rules are judged on the same data, with their numbers estimated on the same open data.
4. What the studies used for sizes were written from cannot be sealed: they know the same decades.

## Looks

| Date | Set | Commit | What for | Result |
|---|---|---|---|---|
