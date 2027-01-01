# Stage 2 check, 1 January 2027

Findings of a fresh, independent checker, unedited. What was done about each is at the end.

Reviewed at commit 28ca706; HEAD moved to 3c9c8fc meanwhile (docs only). I changed nothing in the repository.

**1. Tests**
- Last lines of `tools/test.sh`: `23548 checks, 0 failures` / `12 of 12 tests ran` (7.9 s).
- The tests are real: determinism, save corruption, causes summing to changes, data ranges, map points.
- Gaps:
  - No UI, keyboard or accessibility assertions; screenshots are never checked.
  - Nothing checks for empty months, event casting or leader names.
  - `test_every_country_plays` skips about 3/4 of countries (run.gd:338) and plays 7 months.
  - run.gd:241 can't fail (`strong > weak`, where weak is 0).

**2. Thirty values (seed 20260101).** All source values were fetched live, none cached. Years match.

| Country, fact | Game | Source | Match |
|---|---|---|---|
| BGR milex | 2.0064 | 2.0064 | yes |
| ARE population (m) | 11.5131 | 11.5131 | yes |
| MDV head of state | Muizzu | same | yes |
| ALB unemployment | 8.7 | 8.7 | value yes, **label no** |
| COM capital | Moroni | same | yes |
| BHS milex | missing | none | yes |
| PRT head of state | missing | successor since 9 Mar 2026 | yes |
| AUS GDP (bn) | 1804.898 | 1804.898 | yes |
| GNB population | 2.2495 | 2.2495 | yes |
| WSM head of state | Tuimalealiifano | same | yes |
| DJI capital | Djibouti | same | yes |
| BEN debt | 59.3 | 59.3 | yes |
| LBY balance | −30.5 | −30.5 | yes |
| LTU milex | 3.0798 | 3.0798 | yes |
| XKX unemployment | 10.8 (2024) | 10.8 | yes |
| EGY unemployment | 7.3 | 7.3 | yes |
| PHL balance | −4.5 | −4.5 | yes |
| NAM milex | 2.7663 | 2.7663 | yes |
| ISR balance | −5.2 | −5.2 | yes |
| LIE population | 0.0411 | 0.0411 | yes |
| NRU balance | 3.5 | 3.5 | yes |
| MYS unemployment | 3 | 3 | yes |
| ARG debt | 80.1 | 80.1 | yes |
| FJI milex | 1.33 | 1.33 | yes |
| BOL milex | 1.2145 | 1.2145 | yes |
| GUY unemployment | 11.962 | 11.962 | yes |
| GRC head of government | Mitsotakis | same | yes |
| PNG population | 10.7628 | 10.7628 | yes |
| MUS unemployment | 5.7 | 5.7 | yes |
| NGA head of state | Tinubu | same | yes |

Values: 30/30. Labels: 29/30. Albania is "verified", but the second source (ILO) says 10.9.

**3. Findings by severity**

High
1. **Months with nothing to decide.** I played 44 countries for 36 months, always choosing option 1.
   - In month 21, 38 of 43 had no event; empty months start around month 6.
   - Cause: the event pool runs out (default cooldown is 24 months; sim.gd:875).
   - That briefing doesn't link to Proposals, and the sidebar starts hidden (panels.gd:34; 12_sidebar.png).
   - Missing blocs remove only a few events.
2. **Leader errors marked "verified"** (un_list() in build.py).
   - Cambodia's head of state merges king and prime minister: "…Norodom Sihamoni Manet Hun".
   - Mali's ends "Le Général de Division".
   - Surname only: Congo "Makosso", São Tomé "Ramos".
   - Kenya's head of government is "Same as Head of State"; Japan's head of state is "The Emperor of Japan".
   - The UN list itself looks stale. It shows Win Myint for Myanmar, and Niculescu for Romania since 23 Jun 2025. From memory, both are wrong for 1 Jan 2026, so "appointed before the start" isn't proof of office.
3. **Impossible events.**
   - Seen in play: "Trawlers from Luxembourg in your waters" (France). `fishing` casts any neighbour (events_world.json:16, sim.gd:1013).
   - Seen in play: "Families are crossing from Russia. Thousands arrive each day" (Norway). `refugees` ignores who was invaded (events_world.json:6, sim.gd:1022).
   - Casting also lets Russia ask Ukraine for a military base (10 of 200 seeds; events_world.json:9).

Medium

4. **Causes contradict changes.** The briefing shows one cause per change; in 171 of 1,098 rows its sign is opposite. Example: Growth −0.7, "Return to normal +0.9" (panels.gd:156–167).
5. **"Verified" is too generous** (build.py:47–48).
   - Unemployment has no tolerance check: 19 countries differ from ILO by over 1 point (Belize 2 vs 8.9).
   - Old values stay "verified" despite decision 26: Syria inflation 2019, Sudan and Afghanistan milex 2021.
6. **Ignoring events is too harsh.** 19 of 44 governments were ousted within 36 months, Kenya's after two. France's growth reached −4.3%.
7. **Loose conditions.**
   - "Send aid" is offered to Germany (actions.json:6).
   - Blackouts qualify in 122 countries, including China (events_home.json:13).
   - "Your coalition partner" qualifies for the USA (events_home.json:35).
8. **Low contrast.** Source and status notes are 11 px at 3.24:1 on light cards (rows.gd:111); 4.5:1 is the usual minimum.

Low

9. **Quips remain**, against decision 25: "Permits doubled. So did complaints from residents.", "every camera there is", "Free." (condolences), "Nobody found out."
10. **Unsourced real-world claims** in events_home.json: the NATO 3.5% target (:28), the EU 3% limit (:27), shrinking aid (:31). Calendar events do show sources.
11. Palestine's capital reads "Palestine" on the start card.
12. On Windows and Linux the More menu omits the Go commands (main.gd:578).

**Look:** clean, consistent, good light and dark modes; Crimea, Somaliland, Cyprus and Antarctica are as requested. Weak spots: the start map is small in empty sea and touches the right edge. France's label is blue on blue in Relations mode, and some capital pins have no name. I found no stubs, faked results or default-looking controls. Reduced motion is honoured in springs, map fades and sheets.

**4. Not verified**
- New START, NATO and COP31 source pages: this session's network blocks those hosts. The Secretary-General source does support "end of July 2026". I didn't check the USMCA source.
- Real screen readers, native menus, exported builds, small-window and large-text layouts.
- Anything waiting on Wikidata. The USA currently votes in November 2026 on a two-year parliamentary term, so recheck it after the rebuild.

---

## What was done

1, 3, 4, 6 to 12, the look and the test gaps: fixed the same day. 2 and 5: fixed in `tools/data/build.py`; they reach the game with the next data build, once the Wikidata download ends.
