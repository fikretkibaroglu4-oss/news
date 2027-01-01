# Architecture

Dependencies point one way: `app` → `ui` and `sim`; `sim` knows nothing of screens. Data is built once by `tools/` and only read by the game.

| Part | Files | Job |
|---|---|---|
| Engine | `sim/sim.gd` | The state `s`, reading it, decisions, and the order of a turn. The only entry point for the app. |
| | `sim/economy.gd` | Monthly country model. Each metric moves toward a base plus named parts, so every change has exact causes. |
| | `sim/effects.gd` | Applies authored effects and books each change under its cause. |
| | `sim/world.gd` | Markets, wars, disasters, other governments. |
| | `sim/politics.gd` | Elections, fall of governments, goals. |
| | `sim/parliament.gd` | Parties, seats, agreements, and how votes redraw them. |
| | `sim/levers.gd` | Standing policies: taxes, services, defence. Each starts at the published figure and moves in steps. |
| | `sim/cabinet.gd` | Five ministers: skill, loyalty, briefs, and how well a reform is carried out. |
| | `sim/rival.gd` | The opponent: standing, subject, campaign and answers to it. |
| | `sim/projects.gd` | Building projects: site, pace, bill, trouble, opening. |
| | `sim/war.gd` | The player’s wars: orders, front, cities, threats and peace terms. |
| | `sim/own.gd` | Decisions the player wrote, as plain data: measure, direction, size. |
| | `sim/legacy.gd` | The record of a government and its points. |
| | `sim/desk.gd` | Which requests and reforms reach the player. |
| | `sim/text.gd` | Fills authored text with the country's figures. |
| | `sim/saves.gd`, `content.gd`, `country_data.gd` | Versioned saves, authored content, sourced facts. |
| Components | `ui/` | Theme tokens, rows, glass, springs, number formats, charts, the map. No game rules. |
| Screens | `app/main.gd` | Window layout and navigation. |
| | `app/commands.gd` | Every command, its shortcut and menu place. |
| | `app/panels.gd`, `start_panel.gd`, `sheets.gd`, `modal_card.gd` | What the card and sheets show. |
| | `app/offices.gd` | Pages for ministers, opponent, projects, war and record. |
| | `app/draft.gd`, `reader.gd` | The page for written decisions, and the small model and rules that read them. |
| | `app/sound.gd` | Four recordings. |
| | `app/map_modes.gd`, `country_search.gd`, `game_files.gd` | Map tints, search, save and open. |

Rules that keep it sound:

- The state is one dictionary of plain values. A save is a snapshot of it, and the engine modules are static functions over it, so nothing is hidden elsewhere.
- One seeded random generator. Same seed and same decisions give the same game; `tests/fingerprint.gd` prints a hash per game to prove that a refactor changes nothing.
- Events, reforms, standing policies and actions are JSON. New content needs no code.
- The map is a globe: meshes hold longitude and latitude, and `ui/globe.gd` with `globe.gdshaderinc` projects them. Small country pictures are cut once from the same meshes.
- The map redraws only while something moves.

- The reader only proposes. The player sees the effects and confirms, and the simulation receives a structured decision, so the same save gives the same game with or without the model.

Testing and the daily loop: `development.md`.
