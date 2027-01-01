# Stage 3 check, commit 9eb4d92

Findings of a fresh, independent checker, unedited. What was done about each is at the end.

**Verdict: stage 3 does not yet meet the brief.** The tests pass, the sampled data is sound and the look is good. But elections, budgets, some stated effects and the map for distant countries are wrong in ways any player will meet.

## Tests
`tools/test.sh`, last lines:
```
PASS test_ui
84569 checks, 0 failures
20 of 20 engine tests and 1 screen test ran
```
- **Loosened:** one check. "At most 4 quiet months in 24" became "2 to 17". Decision 41 records the feedback behind it.
- **Cannot fail, or nearly:** the "in range" checks at run.gd:143 test limits the engine itself enforces. run.gd:309 compares a figure with itself after rounding.
- **Not tested:** stated effects against real ones, election timing, whether every democracy has an election, runaway deficits. The first four High findings pass unnoticed.

## Thirty values (seed 20260103)
WB = World Bank, fetched live. V = verified, E = estimated, M = missing.

| # | Value | Game | Source today | Result |
|---|---|---|---|---|
| 1 | Libya defence 2023 | 3.5725 E | WB 3.5725 | match |
| 2 | Kyrgyzstan capital | Bishkek V | WB same | match |
| 3 | Germany capital | Berlin V | WB same | match |
| 4 | Israel population 2025 | 10.1228m V | WB 10,122,800 | match |
| 5 | New Zealand balance 2025 | −4 E | IMF refused (403) | **unchecked** |
| 6 | Laos population 2025 | 7.873m V | WB 7,873,046 | match; label generous |
| 7 | Brazil growth 2025 | 2.2857 V | WB 2.2857 | match |
| 8 | Greece unemployment 2025 | 8.9 V | IMF refused; WB/ILO 8.54 | **unchecked**, plausible |
| 9 | Afghanistan growth 2025 | 1.5 E | IMF refused; WB has no 2025 | **unchecked** |
| 10 | Somalia debt | M | IMF refused; WB 345,063% (2024), skipped as an error | **partly checked** |
| 11 | Timor-Leste growth 2025 | 6.9159 E | WB 6.9159 | match |
| 12 | Ukraine balance 2025 | −17.6 E | IMF refused | **unchecked** |
| 13 | Ireland migrants 2024 | 23.1 V | WB 23.1 | match |
| 14 | Albania homicides 2023 | 1.39 E | WB 1.3871 | match |
| 15 | Saint Lucia migrants 2024 | 4.5 V | WB 4.5 | match |
| 16 | Jamaica income tax 2020 | 8.95 E | WB 33.24% × 26.94% | match |
| 17 | Mongolia tariff 2022 | 5.35 E | WB 5.35 | match |
| 18 | Kiribati income tax 2023 | 6.01 E | WB 7.42% × 80.94% | match |
| 19 | Nicaragua health 2023 | 4.77 E | WB 4.7657 | match |
| 20 | Uzbekistan migrants 2024 | 3.2 V | WB 3.2 | match |
| 21 | Uzbekistan income tax 2023 | 3.2 E | WB 18.79% × 17.04% | match |
| 22 | Thailand head of state | Rama X E | Factbook: Vajiralongkorn | match |
| 23 | Eswatini head of state | Mswati III V | Factbook same | match |
| 24 | Colombia head of state | Petro V | Factbook same | match |
| 25 | Croatia head of government | Plenković V | Factbook same | match |
| 26 | UK head of government | Starmer V | Factbook same | match |
| 27 | Mauritania head of government | Ould Djay V | Factbook "Diay", same date | match |
| 28 | Austria election | Sep 2029 | IPU Sep 2024 + 5 | match |
| 29 | Bahrain election | Nov 2026 | IPU Nov 2022 + 4 | match |
| 30 | Montenegro election | Jun 2027 | IPU Jun 2023 + 4 | match |

25 match and 5 could not be confirmed. None was wrong. Wikidata refused me (429), so leaders were checked against the World Factbook only.

## Findings
I played 590 games: 59 countries, five styles, up to 36 months each. The engine never crashed.

### High
1. **Elections happen a month early, then are announced again.**
   - The vote is decided when the previous month ends (politics.gd:19).
   - After Hungary's April vote was won, April's Overview said "Election this month. Winning is certain" (own picture h2_after_vote). This followed all 98 elections won.
2. **Ruinous deficits barely matter.**
   - With a player simply chasing goals and approval, 105 of 118 games ended with a deficit above 15% of GDP; the median was 32%.
   - Those governments averaged 58% approval. One lost an election and none was overthrown.
   - Switzerland ended at −40% of GDP with stability 97.
   - `warnings()` (politics.gd:57) never mentions the budget. This makes the game trivial, not realistic.
3. **Trade deals promise growth that does not come.** France is told a deal with Tuvalu gives "Growth +0.5 for 51 months" (t1_trade_tuvalu). The engine applies +0.011. The card ignores the size scaling at effects.gd:35.
4. **The map loses distant countries.** Opening Australia, Japan or Tuvalu as France shows neither country, only a line across Asia or Siberia (p1_fra_aus, p2_fra_jpn, t1_trade_tuvalu). The comment at map_view.gd:240 says both can be seen. The map is meant to be the main focus.
5. **Many countries never vote.**
   - Elections need a freedom score of 42 (sim.gd:210). 76 countries with a stored election date start below it, including Türkiye, Nigeria, Pakistan, Thailand, Serbia and Bangladesh.
   - They show "None scheduled" and "Not freely elected".
   - Nepal and Kosovo pass the threshold but have no date. Nepal's is lost because build.py:219 lets an older chamber overwrite the current one. Ten other countries have the same overwrite, so Thailand's date is also wrong.

### Medium
6. **Coups abroad are far too frequent.** Full games average 14.7 in three years, usually two or three in the same country. "The army seizes power in Palestine" appears too (world.gd:52).
7. **Scenarios that do not fit:**
   - Legislators ask the national central bank for lower rates in euro countries (Germany, France, Estonia) and in Tuvalu, Monaco and Nauru.
   - Mexico asks Tuvalu, and Japan asks Liechtenstein, for a military base.
   - Canada asks North Korea for disaster help. 111 of 486 such requests came from rich countries.
   - After an ultimatum, Tuvalu and Nauru fight "at the border with the United States".
   - Jordanian trawlers enter Palestinian waters.
   - "Air quality in Palestine" uses the country's name where the capital belongs.
8. **Defence figures are assumed where a source exists.** 40 countries have none; North Korea, Taiwan and the Emirates all start at the median, 1.72%. The World Factbook, already a source, gives Taiwan 2.4%, the Emirates 4% and North Korea an estimated 20 to 30%. The game does list these as assumed.
9. **Defence choices hide their budget effect.** "Cut defence spending" says it frees money but shows no budget change (d2_defence; panels.gd:45).
10. **The close button covers a policy's plus button** when the card scrolls (15a_budget; main.gd:248).
11. **Growth colours mislead.** France, growing 0.8%, is tinted towards "Shrinking" because the scale centres on 2% (map_modes.gd:12).

### Low
12. 116 of 191 election dates carry no source, and none has a status. The brief asks for both on every value.
13. Brunei's and San Marino's heads of state are "missing", though the Factbook names them.
14. World Bank calls its population figures "midyear estimates"; 140 are marked "verified".
15. Opening Antarctica from elsewhere does not move the map there (a1_antarctica).
16. Sea names have a contrast of 2.8:1 in light mode (ui.gd:22); 4.5:1 is the usual minimum.
17. `shots_globe.gd` produced no picture in 250 seconds here.
18. Ten of 118 games with random choices reached a month with no reform left. Standing policies remained.

## What held up
- The simulation has no screen code and uses one seeded generator. Saves are versioned and detect damage. I found no network code in the game.
- I found no stubs, Apple assets or Apple fonts. Licences are credited.
- Crimea, Somaliland and Northern Cyprus are drawn as asked. No view showed empty space around the globe.
- Light, dark, small-window and large-text layouts are clean, with flags throughout and a visible keyboard focus ring. It does not read as a news game.

## Not verified
- The five IMF values above, and Wikidata and SIPRI directly.
- Exported builds, macOS and Windows behaviour, real screen readers, and speed on a real graphics card.
- The source pages behind the calendar events.

---

# What was done about each (not part of the checker's text)

1. Fixed. A vote is counted when its own month ends, and the count then starts toward the next one. New test over seven countries.
2. Fixed. Large deficits now cost growth and approval. Lenders refuse plans past a limit that depends on income, warn, and after three months over it stop lending. New test spends as much as allowed for 30 months in six countries.
3. Fixed. Estimates use the size of both economies and the effect of measures already taken. Growth from a deal with Tuvalu reads "too small to notice". New test compares the stated and the applied effect.
4. Fixed. If two countries cannot fit in one view, the map shows the other one. New test with eight countries.
5. Fixed. Every country with a regular national vote now holds it, marked "Elected, but not in free elections" where that applies, and tilted toward the government. 25 countries have no such vote, by their system of government in the World Factbook or because none is being held. Nepal, Bangladesh, Thailand and Kosovo use dates announced or held before 1 January 2026.
6. Fixed. Rarer, at most one in five years per country, and only where there is an army. New test.
7. Fixed for every case listed. New test for the central bank, base, disaster help, ultimatum and capital cases. The fishing rule has no test.
8. Mostly fixed. 15 figures come from the World Factbook, North Korea's from the middle of its 20 to 30 percent range. 25 have none there either, mostly very small states, and stay "missing".
9. Fixed. The budget effect is stated.
10. Fixed. Content now scrolls under a title bar.
11. Fixed. The scale centres on zero growth.
12. Fixed. Every date carries a source and a status. Dates counted from the last vote are "estimated".
13. Fixed, as "estimated". Syria's missing head of government is now "No separate office".
14. Fixed. All population figures are "estimated".
15. Fixed, with a test.
16. Fixed: 4.9 to 1 on open water.
17. Fixed. The script waited for a redraw that never came.
18. Not changed. Standing policies and diplomacy stay open in those months.

Tests: the two checks that could not fail were replaced, one by limits for the typical country after ten years, one by a comparison with the published figure.
The tuning player in `tests/balance.gd` now thinks of approval in the year before a vote; the odds of winning were not changed.
