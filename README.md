# Statecraft

A political world simulator for Windows, macOS and Linux, built with Godot 4.8. Govern one of 196 countries from
1 January 2026, one month at a time. It runs offline. Everything after that date is simulated and predicts nothing.

- `game/` the Godot project: `sim` (rules, no UI), `ui` (components and map), `app` (screens), `data`, `tests`
- `tools/` scripts that download the sources and build `game/data`: `tools/data/fetch.py`, `tools/map/build.sh`, `tools/map/flags.sh`, `python3 -I tools/data/build.py`
- `docs/progress.md` status, `docs/decisions.md` design choices

## Sources and licences

World Bank (WDI, WGI, country list), IMF World Economic Outlook October 2026, UN National Accounts, UN Protocol, IPU Parline, SIPRI, Wikidata, CIA World Factbook, UN General Assembly votes (Bailey, Strezhnev and Voeten), Natural Earth.
Every figure in the game shows its source, date and whether it is verified, estimated or missing.

IPU Parline data is licensed CC BY-NC-SA 4.0, which excludes commercial use. Only election dates and term lengths come from it.
The game is free, so this is fine; they must be replaced before it is ever sold.
The election fields in `game/data/countries.json` stay under that same licence. Inter is under the SIL Open Font License 1.1, Lucide under ISC, flag-icons under MIT, Godot under MIT.
