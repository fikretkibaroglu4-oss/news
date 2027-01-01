# Statecraft

A political world simulator for Windows, macOS and Linux, built with Godot 4.8. Govern one of 196 countries from
1 January 2026, one month at a time. It runs offline. Everything after that date is simulated and predicts nothing.

- `game/` the Godot project: `sim` (rules, no UI), `ui` (components and map), `app` (screens), `data`, `tests`
- `tools/` scripts that download the sources and build `game/data`: `tools/data/fetch.py`, `tools/map/build.sh`, `tools/map/flags.sh`, `python3 -I tools/data/build.py`
- `docs/progress.md` status, `docs/decisions.md` design choices

## Builds

`godot --headless --path game --export-release Linux` (or `Windows`, `macOS`) writes to `build/`. macOS 11 on Intel or 13 on Apple silicon is the minimum.
The Mac build is not notarised and the Windows build is not signed, because both need a paid certificate. On first launch macOS asks you to allow the game under System Settings, Privacy and Security.

## Sources and licences

World Bank (WDI, WGI, country list), IMF World Economic Outlook October 2026, UN National Accounts, UN Protocol, IPU Parline, SIPRI, Wikidata, CIA World Factbook, UN General Assembly votes (Bailey, Strezhnev and Voeten), Natural Earth.
Every figure in the game shows its source, date and whether it is verified or estimated. Where no office publishes one, the game says that the estimate is its own.

IPU Parline data is licensed CC BY-NC-SA 4.0, which excludes commercial use. Election dates, term lengths and part of the parliament data come from it.
The game is free, so this is fine; they must be replaced before it is ever sold.
The election and parliament fields in `game/data/countries.json` stay under that same licence. Inter is under the SIL Open Font License 1.1, Lucide under ISC, flag-icons under MIT, Godot under MIT.
