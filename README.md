# CapsDept (working title)

A top-down extraction roguelike about cooking, made with Godot 4.7. The meal you eat sets your build for the run.

- Play: open `game/project.godot` in Godot and press F5.
- Controls: WASD moves, the mouse aims, left mouse uses your chef's own weapon, right mouse your secondary, Space dashes, Q drinks a potion, and E uses what you're next to: the cooking station, another chef, a weapon, or a way out.
- A run: cook in the kitchen, take the top door, clear rooms, and get out with what you found. Dying costs half of it.
- F1 toggles the debug text.
- The practice room is to the right of the kitchen. Its dummy measures your damage, F2 turns enemies on or off, F6 brings the next kind, F7 brings the next miniboss or the Critic, F8 adds a Spore of every level and three boss Spores, F3 adds one of every ingredient in every quality, F4 tries the next secondary weapon, and F5 turns hit effects and sounds on or off.
- The game saves by itself in the kitchen. Delete `%APPDATA%/Godot/app_userdata/CapsDept/save.json` to start over.
- Design: [docs/design.md](docs/design.md) and [docs/ingredients.md](docs/ingredients.md)
- Tests and code layout: [CLAUDE.md](CLAUDE.md)
