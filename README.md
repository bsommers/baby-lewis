# Fog & Gaslight

A third-person action mystery set in London, 1854 (working repo name `baby-lewis`). Godot 4.7, scaffolded with game-factory.

- **Design:** [`spec/`](spec/README.md) — plan, look, characters, gameplay, story, assets, Meshy setup, QA, model routing.
- **Contract:** [`ARCHITECTURE.md`](ARCHITECTURE.md) — layout, autoloads and signals, JSON data contracts, folder ownership, asset rules. Read it before changing code.
- **Swarm:** `docs/swarm/SWARM.md`, `docs/PLAYBOOK.md`.

## Quick start
```sh
tools/install_godot.sh     # project-local Godot into .tools/
tools/run_tests.sh         # headless tests (game/tests/test_*.gd)
tools/godot.sh --path game # open / run the game
```
