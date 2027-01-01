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
