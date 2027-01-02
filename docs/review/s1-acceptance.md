# When is S1 good enough?

Replaces the first list, which the owner rightly rejected on 2 January 2027. It demanded *favourable results* (everything improves, nothing repeats, every loop dies out) with numbers I had picked. A simulation has to show *why* something happens, not that it turns out well.

## Three kinds of check

| Kind | Decides | May it fail S1? |
|---|---|---|
| **Must hold** | logic and bookkeeping; only a fault can break it | yes |
| **Must be explained** | behaviour. What is expected, and why, is written down *before* the run. A surprise is traced to its cause; then either the model is corrected, or the expectation, with a source | only if the cause is not found, or is a fault |
| **Report** | realism, speed, sensitivity | no, in S1. It is shown to the owner |

**Rule for numbers.** A number may decide something only if it comes from one of these: precision of the arithmetic; published data with its own uncertainty; the spread between runs that differ in luck alone (and the size of luck itself comes from data, or a noisy model would pass everything); a limit set by the owner or the machine. Otherwise it is reported, not used as a bar. Bars are committed before the first run; later changes are listed with the reason.

## Must hold

1. **Clicks have no effect, causes do.**
   - The same law again, with nothing added (no money, staff, people reached, time, duty): exactly the same course as without the repeat.
   - **Expansion is real.** More money, places, people or time change cost, staff and reach by what was added. The gain may be smaller, equal or *larger* in proportion; the reason has to be a part of the model (staff runs short, everyone is already reached, a network begins to work, fixed costs are shared). There is no rule that a second time counts less.
   - **Split test:** one expansion of 100,000 places equals ten of 10,000 on the same day, apart from listed fixed costs for each.
   - Repeats later in time may work again where something wore off or new people are reached (campaigns, vaccination, repairs).
2. **Books.** Money, people and staff that leave one place arrive in another. Permitted error: 10⁻⁹ of the month's flow, without drifting one way over the years. Reason: a double holds about 16 digits, some ten thousand additions cost about 10⁻¹² of the sum, the rest is spare. "To the cent" was impossible: at 10¹⁴ two neighbouring doubles lie 1.6 cents apart.
3. **Nothing impossible.** No negative people or stocks, no share outside 0–100%, no missing number out of a calculation. *Extreme* is not impossible, see 7.
4. **Repeatable.** Same seed and commands, same machine: same game to the last digit, also after saving and loading in the middle.
5. **Same rules for 196 countries**, no country codes in the core. Unknown figures stay unknown.
6. **The present game is untouched** and its own tests give the same results as before.

## Must be explained

7. **Loops may reinforce themselves.** Debt spirals, poverty traps, flight, growth that feeds growth, and collapse are wanted where causes lead there; nothing has to return to where it was.
   - List every loop, **money and debt included**: which way it works, source or *assumption*, and what ends it in reality (people, money, lenders, land, time) with the equation that carries this.
   - **Half the time step, same story.** Runs with half-month steps must give the same course within the spread between seeds. If a runaway disappears, it was a fault of the calculation, not of the country.
   - Values beyond anything recorded for a country are listed with their causes and judged against sources. They are not cut off.
   - Every `clamp`, `min`, `max` and fixed threshold in the core is listed as *definition* (a share ends at 100%), *protection of the arithmetic*, or *stand-in for a missing cause*. A stand-in is an open fault and is shown to the owner.
   - Shocks: the worst recorded years of output, prices and harvests from data, in one country and in many at once; over the longest game the game allows.
8. **Problems are connected, not "solved = all better".** Move each condition alone, both ways, then all together, in every country with data.
   - With everything else held still, each *direct* consequence moves the way its link says.
   - Every condition reaches something that people or the state feel. One that reaches nothing is scenery, the main fault of the old core.
   - What follows in total may go either way or stay flat, and some things should get worse (longer lives cost pensions; in the prototype Germany's income *fell* 1.3%). No sign is demanded for income, order or any overall figure.
   - The shares of causes add up to the whole change.
9. **Neglect.** Services wear out as fast as staff leave and buildings age, consequences come later. Recovery may be full, partial, slow or never. Faults are: upkeep that can be left unpaid for ever without consequence, and recovery faster than training and building take.
10. **Countries differ for reasons.** For each instrument, state beforehand how the possible gain, the share carried out and the result should depend on need and on the state's capacity. Report the relation and its range. No bar: my 0.7 was chosen after seeing 0.66–0.95, and the curve of the equation produces part of that by itself. Identical gains despite different circumstances need a reason too.

## Report

11. **Assumptions:** vary each assumed link (grades C and D) over its range. Which answers to 7–10 turn around? Those are uncertain, and the game has to say so.
12. **Reality:** the replay 2000–2018 beside the plain catch-up rule, with an interval over the held-out countries. Spread of ten-year changes beside the real one.
13. **Speed and memory** of the real code, one month and one forecast, and on older instruction sets if possible.

Where luck is involved: same luck in both runs of a comparison, as many seeds as it takes for the error to be clearly smaller than the effect, and the number of seeds stated.

## Numbers of later stages

None of these is approved. Each has to be justified by the rule above before its stage starts.

| Number in the roadmap | Where it came from | What should replace it |
|---|---|---|
| Cost within a factor of two (S2) | my judgement | the published range of each programme |
| Spread within 1.5× of reality (S2, S3) | my judgement | the sampling range of the real figures |
| Better than 13% in the replay (S2) | the plain rule's result here | better than that rule beyond chance, on countries never used |
| No answer above 30%, no instrument above 20% (S3) | my judgement | none: equal answers are right where circumstances are equal. Show that differences follow circumstances, interests and beliefs |
| Month within 0.5 s (6) | my judgement | tried with people on a weak PC |
| 30 examples, 200 letters, 200 samples | round numbers | every kind of case covered; size from the error one is willing to accept |
| 90% bars for AI | derived from the owner's "17 of 18 is not good enough" | the AI investigation proposes, the owner decides |
| 2 GB (1.6 until 2 January 2027) | **owner** | stays |
