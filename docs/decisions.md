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
