# CapsDept

A top-down extraction roguelike about cooking, in Godot 4.7.2 (GDScript, static types, 2D tile-based pixel art). A rebuild of an Unreal project, which is read-only at `D:\Githubs\CapsDept\Caps`: never change anything there. Read [docs/design.md](docs/design.md) before making design changes.

## Current stage

A new game starts with First Night, a short fixed dungeon that teaches the game, after which the kitchen opens up run by run. A complete run works: kitchen, practice room, a dungeon of 18 rooms that grows out of the kitchen's left door, three out of five biomes (Garden, Shore, Cellar, Spice Desert, Bakery) in random clusters that stay secret until you walk in, each with a miniboss, twenty-six enemy types, three chefs, four swappable secondary weapons, forms and flavors from food that change how attacks behave, safe rooms with a stockpot, extraction or death, and saving. Opening a new room fills some cleared ones again, and the map (Tab) shows it. The big door in the kitchen leads to the first boss, the Critic, who sends dishes of your meal back. The current focus is making combat feel great. Art in the old style is a stand-in. Beating him wakes the Mycelium in the kitchen floor, which grows harder dungeons from Spores, levels 1 to 10, with modifiers and six rare ingredients. Boss Spores do the same to the Critic, and beating a level 5 one opens levels 6 to 10. Don't build new biomes or bosses until asked: art for a freezer is in `game/art`, and docs/enemy-ideas.md says what is what. docs/design.md lists what is decided and what is left out.

## Layout

- `game/`: the Godot project.
  - `data/`: dishes, ingredients, reactions, chefs, weapons, biomes and balance numbers. Distances and speeds are in hundredths of a tile (`Data.pixels` converts). A stat list like `[60, 90, 120]` is Table, Choice, Prime.
  - `scripts/core/`: rules with no UI or scene code. `data.gd` (items are `"pepper:2"`, slots are `"main_dish/spice/0"`), `cooking.gd` (stock, slots, meal, discoveries), `recipe.gd` (what a set of items does, reactions included), `run_state.gd` (what outlives a room, plus player stats, potions, chef and weapons), `vitals.gd` (health, shield, effects over time), `hit.gd`, `loot.gd`, `enemy_group.gd` (which enemies a room gets), `floor_plan.gd` (rooms, doors, safe rooms, which rooms refill), `stew.gd` (what is in a stockpot), `spore.gd` (Spores, and the rules of the dungeon one grows), `save_file.gd`. `data/opening.json` has the rooms of First Night and what each teaches step by step (`steps.gd`), and `run.is_open(...)` says what is in the kitchen yet.
  - `scripts/game/`: `main.gd` owns the run and moves the player between rooms. `room.gd` runs one room: doors, enemies, drops. `attacks.gd` does what weapons and forms do, for the player and for a `ghost.gd`, and `flavors.gd` what flavors do at a form's moment. `fighter.gd` is shared by `player.gd`, `enemy.gd` and `dummy.gd`. `enemy.gd` is what all enemies share, and each kind has its own script and scene (`tomato`, `onion`, `crab`, `pea_pod` with `pea`, `garlic`, `popcorn`, `egg`, `clam`, `carrot`, `chili` with `flame`, `rat`, `lemon`, `kettle` with `steam`, `pufferfish`, `honey`, `dough`, `cactus` with `cactling`, `scarab` with `date_ball`, `scorpion`, `vulture`, `twister`, `gingerbread`, `donut`, `cupcake` with `frosting`, `croissant`, `macaron`). `miniboss.gd` is what `beetrice` (with `roots` and `sprout`), `calamari`, `baron`, `cobra` (with `coil`), `cake_queen` (with `slices`) and the boss `critic` (with `cutlery` and `plate`) share, and `boss_bar.gd` shows their health. `lunger.gd` is for those that attack with a short jump. `usable.gd` is anything E works on: waiting chefs, weapon stands, weapon drops, the hearth, stockpots and the boss door. `cooking_station.gd` is the hearth that opens the cooking screen, which is `station*.gd` and `combo_card.gd`. `stockpot.gd` opens `stockpot_menu.gd`, and `mycelium.gd` opens `mycelium_menu.gd`. `spore_pickup.gd` is a Spore on the floor. `effect.gd` is a picture that plays once (slash, impact, dust, explosion), listed in `data/effects.json`, and `Feel.effect(...)` starts it. `guest.gd` is someone in the kitchen with a tip. `status.gd` is the HUD: portrait, health, potions and dishes, and weapons and the bag. `pack.gd` is what the map screen (Tab) says about the meal, bag and Spore. `overhead.gd` shows health, effects, layers and weak moments above a fighter, and `chalk.gd` writes on the floor. `minimap.gd` draws both the small and the big map.
  - `art/`: pixel art, 32 pixels per tile. `art/ingredients/<id>.png`, `art/weapons/<id>.png` and `art/characters/<chef>.png` are found by id. A chef is a strip of 8 frames, one per direction, clockwise from right, and `moves.json` says which rows below it are animations (`Fighter.dress`, `move_frame`). An enemy is a strip of 8 square frames, 48 x 48 in the old style (80 x 80 for minibosses). Those in the new style have their own size, and `offset` in their scene puts their feet about 11 pixels below their position. Their animations are rows below the first one, listed in `moves.json`: `_move()` says which one an enemy shows and `_move_share()` how far it is, so a wind-up can end exactly when the attack lands. Weapons point right. Its position is at the feet, and shots are drawn at chest height. `art/tiles/kitchen.tres` and `dungeon.tres` are what rooms are painted with, and only count for the rules: in the game they are invisible, and `room_art.gd` draws the rooms by what `biomes.json` lists: `looks` (tile set, ground patches, wall decorations), `obstacles`, `big` things for four crates in a square, and `bits` on the ground. `tiles.json` says which picture of a tile set goes where. Obstacles and big things are nodes in the room, so you can walk behind them. Paint walls with the plain wall tile, at least two tiles thick from top to bottom, and obstacles with the crate. A picture used in `_draw` must be kept in a variable of the script, or it turns white. Tiles with a collision shape block movement, shots and paths.
  - `audio/`: stand-in sounds, found by name.
  - `scenes/rooms/`: layouts painted on a `Tiles` layer, 39 x 21 tiles including walls (`Data.ROOM_HALF`), which fills the screen, with (0, 0) in the middle. Walls inside that shape the room are fine. Paint in the Godot editor. Leave the middle and the tile inside each door free; doors are added in code. A new layout must be listed in `balance.json` `floor.layouts`.
  - `tests/`: headless tests.

The owner approved this style: scenery grows out of the walls in groups, never alone on open ground, rooms have ledges, the Mycelium is the way out, and chefs are about 65 pixels tall. A biome with `maps` in `biomes.json` is drawn by `grown_art.gd` with `art/grown` (only the Garden so far), the others by `room_art.gd`. The Garden's enemies, Beetrice, her roots and the effects in `art/effects` are in the new style too. Splashes and puddles are drawn in grey and colored in code. The other enemies, the kitchen and the other biomes are still in the old one.

## Rules

- Cooking rules go in `scripts/core`. The UI only calls `Cooking` and redraws on `changed`.
- Something in the kitchen that a new player shouldn't have yet gets `opens_with` in `kitchen.tscn`, and an entry in `opening.json` `open_after`.
- Tests start with a full pantry (`tests/pantry.gd`) and everything open. Only `test_opening.gd` plays a new game.
- Enemy damage in the dungeon is their number times `_damage_factor()` in `room.gd`.
- Anything that must survive a room change goes in `run_state.gd`, never in a room or the player. What a room must remember goes in its `RoomInfo`.
- Player numbers come from `run.stat(...)`, so meals always count. Hits go through `Fighter.deal`, and effects come from `run.attack_effects(dish)`.
- A weapon is an entry in `weapons.json`. Its `kind` picks the function in `attacks.gd` that does it (`player.gd` for a charge), and its `damage` multiplies the player's. A new secondary also needs a stand in `kitchen.tscn`, and a new chef a place there. The tests check both.
- Forms, flavors and special mixes are in `twists.json`. An ingredient has a `form` per dish and one `flavor` for all of them. A new one must work with every weapon kind, from a ghost, and with all the others: a form calls `flavors.moment(...)`, and a flavor hurts through `_hurt`, never through `strike`, or it could go on forever. Weapon hits go through `strike`.
- Freezes, shaking, numbers, bursts and sounds go through the static functions in `feel.gd`, and never change who gets hurt. Tests that count frames turn `Feel.on` off.
- Every enemy needs its own mechanic to learn, not a variation on another one. A new one needs a script, a scene, an entry in `balance.json` and one in `ENEMY_SCENES` in `room.gd`. Rooms pick from those with a `weight` that their biome lists in `biomes.json`. A miniboss has no weight, and is its biome's `miniboss`. Ideas are in docs/enemy-ideas.md.
- Which biomes a dungeon has is in `plan.biomes`. `Data.biomes` is all there are.
- A hit that can be blocked needs `hit.from`, where it came from. Without it, no guard stops it.
- Sharp pixels are only for artwork: `World` and the room scenes set `texture_filter` to nearest, and so must every ingredient picture in the UI. Leave the project default alone, or text turns blocky.
- Every enemy that rooms can start with needs an `ingredient` it drops. One with `found_only` in `ingredients.json` isn't in the pantry, so it needs an enemy. Each needs a picture, and to fit a slot in every dish. The rules test checks this.
- Everything a Spore changes is in `plan.rules` (see `Spore.rules`). A room has its own `rules`, because an elite room can have one more modifier and the Critic's room uses `Spore.boss_rules`, so ask those inside a room. A new modifier is an entry in `spores.json`: `times` and `adds` change those rules, and anything else asks whether it's in `mods`. The Critic's are in `boss_mods`, and he has them as `mods`. How long an attack is shown never changes.
- A `rare` ingredient has the level it starts to drop from in `ingredients.json`. Anything that picks from all ingredients must leave out `Data.rare()`.
- A new stat needs a base in `balance.json` `player.stats` and a text in `stat_text`. The rules test checks this, and that every reaction can be cooked.
- Tell the player things in the world first (a ring, a glow, stars, a prompt next to what it's about), then with a small icon in the HUD, and put details on the map screen. No lists of text over the game. `debug_text()` only shows after F1. A new enemy says when it's weak with `is_weak()`, and what is left of its layers with `pips()`.
- Never show an undiscovered effect or reaction in the UI, or the biome of a room you haven't been in.
- Something that moves fast must check for hits along its path (see `shot.gd`), not wait for an Area2D signal, which comes late.
- Rooms aren't at the world origin, so never mix `position` (in the room) with `global_position`. In tests, `at()` and `add_enemy` use the world.
- A dish can be switched off during a fight (`Cooking.send_back`). Anything new that reads `_active` must skip those, see `_works`.
- `grown.json` has rooms with high ground, in letters (see `_paint` in `room.gd`), and `RoomInfo.map` says which one a room is. Ledges stop whoever walks, shots fly over them, and a dash only gets you down. Stairs go down to the south. The middle and a way to all four doors stay free, which the Garden test checks.
- The way out is `ring.gd` in every biome, and `threads.gd` carries you off, so in tests use `take_way_out()`.
- Warnings on the floor are drawn at `z_index` -1, so anything lying on the floor of a room goes below that.
- Something added to a meal during a run goes in `Cooking.extras`, never in a slot.
- Tests must use their own save path, never `user://save.json`, which is the owner's progress.
- Scripts reference each other with `preload` constants, not `class_name`.
- In `.tscn` files, `script` must come before the exported values it declares, or they are silently dropped.

## Commands

Run from `game/`. `godot` is `C:/Users/antho/Documents/Godot_v4.7.2-stable_win64.exe/Godot_v4.7.2-stable_win64_console.exe`.

```
godot --path .                                                                # play
godot --headless --path . --script res://tests/test_rules.gd                  # must print RULES OK. Faster in two at once: -- --part=floors, rest
godot --headless --fixed-fps 60 --path . --script res://tests/test_game.gd    # plays the real scene; must print GAME OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_enemies.gd # what each enemy does; must print ENEMIES OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_twists.gd  # every form and flavor with every weapon; must print TWISTS OK. Faster in three at once: -- --part=forms, flavors, pairs
godot --headless --fixed-fps 60 --path . --script res://tests/test_boss.gd    # the Critic; must print BOSS OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_spores.gd  # the Mycelium and every modifier; must print SPORES OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_boss_spores.gd  # what boss Spores do to the Critic; must print BOSS SPORES OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_opening.gd # First Night, and the kitchen after it; must print OPENING OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_garden.gd # grown rooms, ledges, the way home and the chefs' animations; must print GARDEN OK
godot --headless --fixed-fps 60 --path . --script res://tests/test_run.gd     # plays whole runs on a random floor; must print RUN OK
godot --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/test_game.gd -- --shots=C:/some/folder    # screenshots, without sound. Add --disable-vsync before --path, or it is many times slower
```

Run all ten tests after any change. They are independent, so run them at the same time. Ask before pushing.
