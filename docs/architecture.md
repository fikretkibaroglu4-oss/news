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
| Thinking | `sim/council.gd` | Everything that could be decided this month, judged by what the country needs. |
| | `sim/life.gd` | Living circumstances: poverty, crime, fighting, doctors, what exists in the country. Starts from published figures, then belongs to the state. |
| | `sim/needs.gd` | Whether a decision fits those circumstances and what the player wants. |
| | `sim/reason.gd` | Tries decisions out in a copy of the country model and searches for the best plan of up to three. |
| | `sim/memory.gd` | What was decided, what came of it, what other governments and the opponent remember. |
| | `sim/orders.gd`, `delegation.gd` | Standing instructions of the player, and what ministers may decide alone. |
| | `sim/minds.gd` | What other governments want and do about it. |
| | `sim/forecast.gd`, `statement.gd` | The range the dice allow, and public promises. |
| | `sim/desk.gd` | Which requests and reforms reach the player. |
| | `sim/text.gd` | Fills authored text with the country's figures. |
| | `sim/saves.gd`, `content.gd`, `country_data.gd` | Versioned saves, authored content, sourced facts. |
| Components | `ui/` | Theme tokens, rows, glass, springs, number formats, charts, the map. No game rules. |
| Screens | `app/main.gd` | Window layout and navigation. |
| | `app/commands.gd` | Every command, its shortcut and menu place. |
| | `app/panels.gd`, `start_panel.gd`, `sheets.gd`, `modal_card.gd` | What the card and sheets show. |
| | `app/offices.gd` | Pages for ministers, opponent, projects, war and record. |
| | `app/draft.gd`, `reader.gd` | The page for written decisions, and the small model and rules that read them. |
| | `app/advisor.gd`, `answers.gd` | Answers questions by trying things out with `sim/reason.gd`, and says why. |
| | `app/sources.gd` | Online mode: read-only lookups at a fixed list of official sources. |
| | `app/sound.gd` | Four recordings. |
| | `app/map_modes.gd`, `country_search.gd`, `game_files.gd` | Map tints, search, save and open. |

Rules that keep it sound:

- The state is one dictionary of plain values. A save is a snapshot of it, and the engine modules are static functions over it, so nothing is hidden elsewhere.
- One seeded random generator. Same seed and same decisions give the same game; `tests/fingerprint.gd` prints a hash per game to prove that a refactor changes nothing.
- Events, reforms, standing policies and actions are JSON. New content needs no code.
- The map is a globe: meshes hold longitude and latitude, and `ui/globe.gd` with `globe.gdshaderinc` projects them. Small country pictures are cut once from the same meshes.
- The map redraws only while something moves.

- The reader only proposes. The player sees the effects and confirms, and the simulation receives a structured decision, so the same save gives the same game with or without the model.

## How advice comes about

1. The network and a few rules find out what is asked: a decision, a comparison, a plan, a cause, a memory.
2. `SimNeeds` surveys the country's problems. Every decision names the problems it answers, and every problem the signs it is known by (`data/content/needs.json`). What answers no problem of this country is not suggested, however much it lifts a figure. What would worsen a serious one is not either. Emergency powers and the like need a grave state.
3. A sign nobody publishes is *unknown*, never zero. The advisor says so and leaves the judgement to the player.
4. `SimReason` plays the coming months with and without the decisions that are left, and weighs the difference.
5. Ministers, delegated decisions, plans and short lists all pass through step 2. There are no exceptions for single countries or questions.

An alternative to a decision must be meant for the same problem as the decision asked about.

Real figures reach the simulation in one way only: as the starting values of a new game. Online answers are shown beside an answer, marked as real-world data, and never written into the state.

Judgement calls, not sourced: the thresholds and speeds in `needs.json`, the weights in `SimCouncil.needs` and `SimReason.UNIT`, and how long governments remember (`SimMemory`).

Testing and the daily loop: `development.md`.
