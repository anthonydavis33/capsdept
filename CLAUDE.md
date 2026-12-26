# CapsDept

A top-down extraction roguelike about cooking, in Godot 4.7.2 (GDScript, static types, 3D). A rebuild of an Unreal project, which is read-only at `D:\Githubs\CapsDept\Caps`: never change anything there. Read [docs/design.md](docs/design.md) before making design changes.

## Current stage

First playable: one room, one enemy type, the full station, and Pepper. The owner played it and chose Godot for good (December 2026). The next milestone is being planned; don't build the dungeon, extraction or boss until asked. Reactions, dodge, secondary attack and potion don't exist yet; the station says "No effect yet" for them.

## Layout

- `game/`: the Godot project.
  - `data/`: dishes, ingredients and balance numbers. Distances and speeds are in hundredths of a metre (`Data.metres` converts). A stat list like `[60, 90, 120]` is Table, Choice, Prime.
  - `scripts/core/`: rules with no UI or scene code. `data.gd` (items are `"pepper:2"`, slots are `"main_dish/spice/0"`), `cooking.gd` (stock, slots, meal), `run_state.gd` (what outlives a room, plus player stats), `vitals.gd` (health and burning).
  - `scripts/game/`: `main.gd` owns the run state and swaps rooms. `fighter.gd` is shared by `player.gd` and `enemy.gd`. `station*.gd` is the cooking screen.
  - `tests/`: headless tests.

## Rules

- Cooking rules go in `scripts/core`. The UI only calls `Cooking` and redraws on `changed`.
- Anything that must survive a room change goes in `run_state.gd`, never in a room or the player.
- Player numbers come from `run.stat(...)`, so meals always count. Hits go through `Fighter.take_hit`.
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

Run both tests after any change. Ask before pushing.
