# CapsDept

A top-down extraction roguelike about cooking, in Godot 4.7.2 (GDScript, static types, 2D tile-based pixel art). A rebuild of an Unreal project, which is read-only at `D:\Githubs\CapsDept\Caps`: never change anything there. Read [docs/design.md](docs/design.md) before making design changes.

## Current stage

Cooking milestone done and moved from 3D to 2D: one test room with a practice dummy and one enemy type, all five actions, the first 10 ingredients and 7 reactions. The owner chose Godot for good (December 2026). The next milestone, a complete run, is described in docs/design.md; don't start it until the owner has settled its open questions. What is left out on purpose is listed in docs/design.md.

## Layout

- `game/`: the Godot project.
  - `data/`: dishes, ingredients, reactions and balance numbers. Distances and speeds are in hundredths of a tile (`Data.pixels` converts). A stat list like `[60, 90, 120]` is Table, Choice, Prime.
  - `scripts/core/`: rules with no UI or scene code. `data.gd` (items are `"pepper:2"`, slots are `"main_dish/spice/0"`), `cooking.gd` (stock, slots, meal, discoveries), `recipe.gd` (what a set of items does, reactions included), `run_state.gd` (what outlives a room, plus player stats and potions), `vitals.gd` (health, shield, effects over time), `hit.gd`, `loot.gd`.
  - `scripts/game/`: `main.gd` owns the run state and swaps rooms. `fighter.gd` is shared by `player.gd`, `enemy.gd` and `dummy.gd`. `station*.gd` is the cooking screen.
  - `art/`: placeholder pixel art, 16 pixels per tile. `art/ingredients/<id>.png` is found by ingredient id. `art/tiles/kitchen.tres` is the tile set, and tiles with a collision shape block movement, shots and paths.
  - `scenes/room.tscn`: a room painted on its `Tiles` layer, with (0, 0) in the middle. Paint in the Godot editor.
  - `tests/`: headless tests.

## Rules

- Cooking rules go in `scripts/core`. The UI only calls `Cooking` and redraws on `changed`.
- Anything that must survive a room change goes in `run_state.gd`, never in a room or the player.
- Player numbers come from `run.stat(...)`, so meals always count. Hits go through `Fighter.deal`, and effects come from `run.attack_effects(dish)`.
- A new stat needs a base in `balance.json` `player.stats` and a text in `stat_text`. The rules test checks this, and that every reaction can be cooked.
- Never show an undiscovered effect or reaction in the UI.
- Something that moves fast must check for hits along its path (see `shot.gd`), not wait for an Area2D signal, which comes late.
- Scripts reference each other with `preload` constants, not `class_name`.
- In `.tscn` files, `script` must come before the exported values it declares, or they are silently dropped.

## Commands

Run from `game/`. `godot` is `C:/Users/antho/Documents/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.

```
godot --path .                                                                # play
godot --headless --path . --script res://tests/test_rules.gd                  # must print RULES OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_game.gd    # plays the real scene; must print GAME OK
godot --fixed-fps 60 --path . --script res://tests/test_game.gd -- --shots=C:/some/folder    # screenshots
```

Run both tests after any change. They are independent, so run them at the same time. Ask before pushing.
