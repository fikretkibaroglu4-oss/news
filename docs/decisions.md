# Decisions

One line each, newest last. "Why" in brackets.

1. Godot 4.8-stable, GDScript, Compatibility renderer [newest stable tag in the engine repository; widest desktop GPU support; the game is 2D].
2. Layout: `game/sim` knows nothing of UI; `game/ui` is the component kit; `game/app` joins them; `tools` builds data.
3. Map: Natural Earth 1:10m in its ISO point of view, Kosovo cut from Serbia using the default set [closest to UN-recognised borders while showing all 196]. Western Sahara is shown, not playable. Territories are folded into their sovereign.
4. Projection: Equal Earth, central meridian 11°E [equal area, and no country is split at the map edge except tiny slivers].
5. Every metric moves toward a target that is a sum of named parts, so causes add up exactly to each change. A test enforces it.
6. Saves: readable JSON header plus exact binary state with SHA-256 [Godot's JSON text rounds floats; loaded games drifted].
7. Three decisions a month is the only currency. No action points, budgets or sliders to manage.
8. Approval, stability and similar starting scores that no source publishes directly are derived by formula and marked "estimated".
9. Blue/gold map scale, and every gain or loss carries an arrow and sign [readable with colour-vision deficiency].
10. Inter typeface and Lucide icons [open licences; Apple's fonts and symbols may not be shipped].
11. macOS uses the global menu bar; Windows and Linux use one More menu. Ctrl+B toggles the sidebar there, Control-Command-S on Mac.
12. Losing office does not force a restart: continue as the successor or pick another country.
13. Player feedback, 1 Jan 2027: look like Apple News, current with the 27 systems, still a strategy game. Result: heavy titles with the date in grey, a lead card over a grid, article-style decision pages. Mechanics unchanged.
14. From the macOS 27 cycle: sidebar attached to the window edge, one frosted toolbar, tighter corners, a darker hairline on glass, more opaque glass. Content pages are opaque; glass is only for chrome over the map.
15. Accent is now red. It marks the primary action, selection and unanswered matters. Topic colours appear only in cover art [HIG branding, Sept 2026: put brand colour in content, not controls]. The hostile end of the map became gold so it cannot be mistaken for the accent.
16. Story pictures are drawn from the game map [no licensed photos needed, nothing that looks like real reporting].
17. Data scripts identify themselves honestly as automated clients, as Wikidata's access policy asks.
18. Player feedback, 1 Jan 2027: cleaner. Six sidebar rows, one figure in the toolbar, search as an icon, decisions as three dots. Causes, goals, minor actions and sources sit behind disclosures. Nothing was removed from the game.
19. Player feedback, 1 Jan 2027: map first. The map fills the window; panels are one floating card no taller than its content, closed with Esc, the close button or a click on open sea. The sidebar starts hidden.
20. Crimea is drawn as Ukraine, Somaliland as Somalia, Northern Cyprus and the buffer zone as Cyprus [player request, matches UN positions]. Golan Heights is drawn as Syria and Western Sahara whole for the same reason. Antarctica is a named region nobody can play.
21. This replaces decision 3: the map now uses Natural Earth's default edition plus those rules [its ISO edition has no Crimea at all].
22. Scenarios: an event quotes the country's own figures, and appears only where it makes sense (EU deficit rule, NATO target, OPEC quotas, transit ports for landlocked states, debt talks, aid cuts, war mobilisation, coalition or security-service trouble by type of government).
23. Events fixed on the real calendar use only sources published before 1 January 2026, shown with the event. What really happened later in 2026 is never used.
24. Player feedback, 1 Jan 2027: like Apple Maps. Shaded land and sea floor, slanted sea names, capital pins, floating pill controls, place card on the left. Made from public domain Natural Earth data; nothing of Apple's is copied.
25. Player feedback, 1 Jan 2027: professional, polished and clean, nothing edgy. This replaces decision 15: the accent is a calm blue. Thinner outlines, a small grey shield for a war, placed on the shared border. Headlines, results and option notes are plain and neutral; no quips, no graphic detail.
26. Country data comes from the World Bank, IMF, UN and IPU, with Wikidata only for what they lack. "Verified" means reported for 2024 or 2025 by the source or agreed by two sources; projections and modelled or older values are "estimated"; the rest is "missing". A missing figure starts at a median, and the country page lists it as assumed.
27. Impossible published values are skipped as source errors (Somalia's debt of 345,000 percent of GDP). The limits are in `tools/data/build.py`.
28. UN voting records are not used: the UN Digital Library turns automated clients away. Relations start from shared blocs, freedom gap, region, borders and wars.
29. Which countries vote for a president (and so which election counts) is a design judgement listed in `build.py`. Invaded countries do not hold elections while the war lasts.
30. Reforms add up to less and less, and richer economies have less room to grow faster. A government falls when order drops well below what its country is used to, so fragile states are playable.
31. A country that starts at war starts with figures that already include the war; only changes count. Relations between countries at war are never better than hostile.
32. Player decision, 1 Jan 2027: the game stays free. IPU election data (CC BY-NC-SA 4.0) is therefore kept, credited in the README and in Sources and Licences.
33. Player feedback, 1 Jan 2027: optimized, sound engine and architecture. `sim.gd` (1,100 lines) became seven modules and `main.gd` (876 lines) gave up menus, search, files, map colours and sheets. Game fingerprints before and after the split were identical.
34. Leaders are "verified" only when Wikidata and the UN protocol list name the same person; the UN list alone is late for some countries. Figures older than 2024, or more than a set distance from a second source, are "estimated".
35. A month without an event brings back a matter settled at least a year ago, or puts the two best proposals on the briefing. Ignoring an event costs 40 percent less than at first.
36. Countries at war with the player never appear as partners in ordinary events; fishing needs two coasts; refugees come only from countries under attack; aid goes to poorer, struck or invaded countries.
37. Player feedback: 3D. The map is a globe. This replaces decision 4. Player feedback after that: no emptiness around it. The widest view now always reaches past the corners of the window; a test checks every window shape and distance.
38. Panels float over the map, and the map answers the page: a line joins two countries on a page about both, Economy, Security and Diplomacy tint the map.
39. Player feedback: nothing that looks generated. Gradient pictures, glow and rows of arrows are gone. The only pictures are cut from the game's own map, on the start screen.
40. Player feedback: flags. From flag-icons (MIT), always beside the name. Flags are used as that set ships them.
41. Player feedback: not a game of reacting to news. A month opens on goals, the plan and what can be changed. All fitting reforms are open at any time (before: five picked by the cabinet). Requests from others come in about two months of three and sit below the plan. This replaces decision 35 and the "lead story" of decision 13.
42. Standing policies answer "no sliders" and "not oversimplified" together: one step a month, four either way, in real units where a figure is published. One step is a decision like any other and may fail in the legislature. Sizes of effects are design values, not estimates from research.
43. Goals belong to the player: three at most, free to change in the month they are made, two points of approval to drop later.
44. Player feedback: do not oversimplify. Every choice states its expected effects with size, timing and odds; each country page lists why relations stand where they do; Economy shows the budget by source and use.
45. Relations at the start come from distance between voting records in the General Assembly (ideal points to 2019, the last session in the public file), shared organisations, treaties, and conflicts of 2025 listed with sources in `tools/data/curated.json`. This replaces decision 28. The weights are design values.
46. Leaders and presidential election months are checked against a third source, the CIA World Factbook. Eight heads of government that the lists got wrong or left out were read from news reports and are marked "estimated".
47. A government falls only after more than two months below the breaking point, with a warning first. Growth from reforms is capped lower than before, because stacking them gave India 9.7 percent a year.
48. The Pacific Islands Forum no longer counts as a shared organisation.
49. Countries with regular but unfree elections vote too; the field tilts toward the government by 0.55 points of approval for each point of freedom below 42 [design value]. One-party states, absolute monarchies and kingdoms whose ruler picks the government do not.
50. Lenders finance deficits up to about 7 percent of GDP in poor countries and 11 percent in rich ones, or 3.5 points beyond the starting deficit if that is larger [design values].
51. The World Factbook fills gaps in defence spending and names the system of government and the currency. The central bank only appears where a country has its own money.
52. A scrolled page keeps its title in a bar at the top, with Back and Close, as Apple's apps do.
53. Player feedback: nothing missing. Where an office publishes a figure it is used, however old, with its date. Where none does, the game estimates it from similar countries and says so on screen; 9 figures were read one by one from national offices and news reports. This replaces the "missing" of decision 26.
54. The World Factbook is pinned to its edition of 11 December 2025, the last before the start date.
55. Player feedback: accurate maps, major parts only. Coasts and borders are drawn from 1:10m data, simplified by at most 60 m near the surface. Disputed borders are dashed. 32 great rivers, large lakes, ice shelves, capitals and 356 cities; no roads, no minor names.
56. Parliaments: real parties and seats for 155 countries (World Factbook, IPU). Seats decide how easily bills pass. A party can be won over for a year in return for money. Where the sources do not say who governs, the party of the head of government or the largest is taken, marked "estimated". How seats move at an election is a design value.
57. Trade: the five largest buyers and sellers from the World Factbook. A partner's slump and sanctions are felt in proportion to trade.
58. 40 disputes of 2025, each with a source, in three grades. This mends relations that UN votes alone got wrong.
59. Dams upstream come from the river lines of the map: joined into networks, with water flowing toward the nearer sea. Checked by test for the Nile, Euphrates and others.
60. Old disputes can turn into wars, about one in several years, never between two nuclear powers.
61. A second loss of credit within five years ends the government.
62. Charts use one scale and one line: published years in grey, the months of the game in blue.
63. No sound. I cannot hear what I would be adding, and silence is honest.
64. The icon is drawn by `tools/icon/build.js` from the map's own outlines.
65. Player feedback: nobody attacks, alliances do nothing, war has no prize. Hostile neighbours now threaten and then attack, pacts count for whoever was attacked, and the winner sets the terms.
66. Player feedback: elections were won by sending protests. Gestures wear off (`s.stage`), and goals that are already met are no longer offered.
67. Player feedback: more management. Ministers carry out reforms, so results vary with their skill; estimates are shown as a range. Projects are paid for over years. Briefs and war orders cost no decision, because they are settings, not acts.
68. Choices say in words what they help and hurt. Figures come on the page of the choice.
69. Player feedback: decisions in the player's own words, with limited local AI. The model only names the subject. Rules read direction, size and country. Anything unsure is asked back, and nothing happens without confirmation.
70. The model is distilled, not downloaded: a general sentence model is 90 MB, this is 2.6 MB and reads a sentence in about 5 ms.
71. Written requests for violence against people are refused in one sober sentence.
72. Player feedback: professional, nothing that looks cheap. No jokes in texts. Sounds are recordings, quiet, four in all, and can be turned off. This replaces decision 63.
73. Ports stand only in cities with a port: Natural Earth's list, or the country's main port named by hand.
74. Tabular figures are off: in Inter they also widen every comma, full stop and hyphen in running text.
75. One command checks everything (`tools/check.py`), and GitHub runs it on every push. The balance of the game has limits that fail the build like any other test.
76. Money is shown in US dollars, or in euros, yen, pounds or yuan at the average rates of 2025. The simulation counts in dollars.
77. The advisor reasons with the game's own country model instead of a larger language model: its numbers are then the game's numbers, and the same question gets the same answer.
78. Player feedback: the advisor proposed talks with armed groups in Germany because they raise stability. Every decision now names the problems it answers, and advice has to fit the country. A general rule, no exceptions by country.
79. Living circumstances start from published figures and then belong to the game. Missing figures stay missing: unknown is not none.
80. Talks with armed groups, or a campaign against them, need armed groups. Interest rates need a currency of one's own.
81. Online mode looks up context for advice. It is off by default, read-only, limited to listed official sources, and never changes the game.
82. A source that was never reached by the game itself stays in the list, switched off.
83. Delegation is a convenience: ministers achieve less than the player's own decisions, and the balance test keeps it that way.
84. An AI twice the size read sentences no better beyond chance and was dropped.
85. The cabinet’s suggestions on the front page follow the same relevance rule as the advisor. A reform that answers no problem here stays available, but nobody suggests it.
86. The version shown to players is “Alpha 1.0”. Releases are tagged `alpha-1.0` and marked as a pre-release.
