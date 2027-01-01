# Stage 4: independent check

The report of a fresh checker on commit 068df16, unedited.

**Verdict: the last stage does not yet meet the brief.** The game runs, saves, plays well and looks good. But several starting relations are plainly false, some leaders are wrong while marked "verified", and the Mac build carries the Godot logo as its icon.

## Tests
`tools/test.sh`, last lines:
```
PASS test_ui
84231 checks, 0 failures
27 of 27 engine tests and 1 screen test ran
```
- **Can they fail?** Yes. I broke five of the fixes one at a time in a throwaway copy: election month, effect scaling, central bank rule, lending limit and coup rate. The matching test failed each time.
- **Loosened since 9eb4d92?** I found nothing. The "in range" check that could not fail was replaced by tighter limits.

## Thirty values (seed 20260104)
WB = World Bank, fetched live. V = verified, E = estimated, M = missing.

| # | Value | Game | Source today | Result |
|---|---|---|---|---|
| 1 | Malawi defence 2025 | 1.1455 V | WB 1.1455 | match |
| 2 | Spain growth 2025 | 2.592 V | WB 2.592 | match |
| 3 | Kyrgyzstan defence 2025 | 2.9171 V | WB 2.9171 | match |
| 4 | Sweden unemployment 2025 | 8.9 V | IMF refused (403); WB/ILO 8.69 | **unchecked**, plausible |
| 5 | Grenada capital | Saint George's V | WB same | match |
| 6 | Mexico unemployment 2025 | 2.6 V | IMF refused; WB/ILO 2.67 | **unchecked**, plausible |
| 7 | Norway debt 2025 | 54 E | IMF refused | **unchecked** |
| 8 | Paraguay population 2025 | 7.0131m E | WB 7,013,078 | match |
| 9 | Lesotho renewables 2022 | 34.9 E | WB 34.9 | match |
| 10 | Cabo Verde homicides 2020 | 6.99 E | WB 6.9946 | match |
| 11 | New Zealand tariff 2022 | 1.7 E | WB 1.7 | match |
| 12 | Panama schools 2025 | 2.95 V | WB 2.9537 | match |
| 13 | Libya income tax | M | WB has none | match |
| 14 | Maldives transfers 2021 | 8.46 E | WB 28.71% × 29.48% | match |
| 15 | El Salvador wages 2023 | 11.43 E | WB 40.94% × 27.92% | match |
| 16 | San Marino heads of state | Rossi and Bugli E | Factbook same | match |
| 17 | Belarus head of state | Lukashenka V | UN and Factbook same | match |
| 18 | Brunei head of state | Hassanal Bolkiah E | Factbook same | match |
| 19 | Egypt head of government | Madbouly V | UN and Factbook same | match |
| 20 | Senegal head of government | Sonko E | Factbook same | match |
| 21 | South Korea head of government | Lee Jae Myung E | Factbook: Kim Min-seok, since 3 July 2025 | **wrong** |
| 22 | Central African Republic election | Dec 2032 V | Factbook Dec 2032 | match |
| 23 | China election | none | Factbook: chosen by the congress | match |
| 24 | Kyrgyzstan election | Nov 2030 E | IPU Nov 2025 + 5 | match, see Low 10 |
| 25 | Micronesia election | May 2027 E | Factbook 2027, last in May | match |
| 26 | Poland system | parliamentary republic | Factbook same | match |
| 27 | Mauritania system | presidential republic | Factbook same | match |
| 28 | Chile system | presidential republic | Factbook same | match |
| 29 | Lesotho own money | yes | Factbook: maloti | match |
| 30 | Thailand own money | yes | Factbook: baht | match |

26 match, 3 could not be checked, 1 is wrong. Values 26 to 30 carry no source, date or status in the data.

## Findings

### High
1. **Starting relations contradict well-known facts.**
   - Israel and Palestine start "Cordial +11" (own picture l_isr_pse).
   - Algeria and Morocco start "Friendly +47", though ties were cut in 2021.
   - India and China are "Friendly +38", Serbia and Kosovo "Cordial +24", Armenia and Azerbaijan "Cordial +14". Ukraine and Belarus are "Neutral +7".
   - Causes: UN votes that end in 2019, only nine listed disputes (`curated.json`), and no organisations at all for Palestine, not even the Arab League.
   - This drives trade, requests and the map. It fails "more accurate" and "realistic".
2. **Leaders are wrong, some marked "verified".**
   - Iran and Myanmar show "No separate office, verified". The Factbook names Masoud Pezeshkian and Nyo Saw. Iran's president appears nowhere on its page.
   - South Korea is value 21.
   - Sri Lanka's president is spelled "Anura Kurankan Dissanayake, verified". The UN and the Factbook write "Kumara".
   - Decision 46 says leaders were checked against the Factbook; these contradict it.
3. **The builds have no icon of their own.**
   - The Mac icon is the Godot logo. The largest Windows icon is a plain blue square.
   - `project.godot` sets no icon. For a stage called "polish and builds", under Apple-grade rules, this is the first thing anyone sees.

### Medium
4. **The Mac build promises systems it cannot run on.** Info.plist says macOS 10.15 (Intel) and 11 (Apple silicon). The program itself is built for 11 and 13. It is also only ad-hoc signed and not notarised, so macOS will block a downloaded copy. The README does not say so.
5. **Losing all credit is survivable.** In 105 five-year games over 21 countries, a player who chased approval alone was cut off by lenders 182 times, usually twice per game. That player still won 76 of 90 elections.
6. **Some scenarios still do not fit.**
   - Bulgaria's legislators question their central bank over rates. Bulgaria joined the euro on 1 January 2026, the start date.
   - Of 88 "detains one of your citizens" events, 42 accuse the United States.
   - Playing Russia, India or Armenia "has been paying part of the cost" of the war.
   - Dams are planned "upstream" by any neighbour, with no river data: Israel for Palestine, Cambodia for Thailand.
7. **Stimulus hides its inflation.** The card says +0.4. The engine gave +1.2 in all eight countries tried, because the deficit it causes also raises prices.
8. **Election dates show no source or status on screen** (`panels.gd:675`). The README says every figure does.

### Low
9. No new war began between other countries in eight five-year runs. Security abroad is static.
10. Kyrgyzstan votes only for parliament in 2030. The Factbook lists a presidential election in 2027.
11. "Drake Passage" is printed across the Antarctic Peninsula, and "Bellingshausen Sea" runs over the coast (10_antarctica, `map.json`).
12. Guyana's head of government reads "Brigadier (Ret'd) Mark Phillips". The Factbook names President Ali.
13. Godot is credited, but I found no copy of its licence text in the project or on screen.

## The 18 earlier fixes
- **Hold:** 1 (113 countries checked, no vote in a wrong month), 4, 5, 6 (about five coups in five years, none repeated), 8 to 11, and 13 to 17.
- **Partly:** 2 (finding 5), 3 (finding 7; most of 272 comparisons agreed), 7 (finding 6), 12 (in the data, not on screen).
- **18** was declared unchanged, and is.

## Difficulty and variety
| Player, 21 countries, 60 months | Elections won |
|---|---|
| Sensible, reading the estimates | 85 of 90 |
| Random choices | 47 of 89 |

Doing nothing usually loses. Fair, if a little easy. Variety lasts: 24 to 34 different events in five years, no event more than three times, and 21 to 27 events after month 24.

## Builds
- **Linux:** I played Kenya from January to June 2026 by keyboard only, quit, restarted and continued. `xdotool` is absent, so I sent key presses through the X test library. It ran with networking switched off and opened no internet connection. "Save As" reported that no file chooser was available here; monthly autosave worked.
- **Windows:** 64-bit Intel, windowed, version 0.1.0.0, unsigned.
- **macOS:** Apple silicon and Intel, identifier `game.statecraft.desktop`, privacy file present and declaring no tracking.

## Look
Clean and professional, map first, with flags throughout. I saw no empty space around the globe and nothing that reads as a news game. Light, dark, small window, large text and high contrast all hold together. Distant countries now appear on the map.

## Not verified
- The three IMF values. Wikidata refused me (429).
- Launching on Windows or macOS, Gatekeeper, the Mac menu bar, and native file dialogs.
- Real screen readers, reduced motion in movement, and speed on a real graphics card.
- The pages behind calendar events.


---

# What was done about each

1. Relations: 31 more disputes of 2025 with sources, Palestine's organisations added, and a test that names eight pairs.
2. Leaders: the Factbook now decides where the two lists disagree. South Korea, Iran, Myanmar and Sri Lanka are right.
3. Icon: own icon on all three systems.
4. macOS minimum is now 11 (Intel) and 13 (Apple silicon), read from the program itself. The README explains that the build is not notarised.
5. Losing credit costs approval for two years, and a second time within five years ends the government. Tested.
6. Bulgaria uses the euro. Detentions only happen in countries that are not free. Only the attacked country hears about its war funding. Dams need a shared river, taken from the map data.
7. The estimate now includes prices moved by the deficit and by growth. Tested.
8. Election dates show their source and status.
9. Old disputes can turn into wars.
10. Kyrgyzstan votes for a president in January 2027, a date set in 2025.
11. Both sea names moved into open water.
12. Titles are stripped. The Factbook lists Mark Phillips as prime minister of Guyana, so he stays as head of government.
13. All licence texts open from Sources and Licences.

Values 26 to 30: the system of government and the currency now show their source on the country page.
