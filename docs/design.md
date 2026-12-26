# Design

[ingredients.md](ingredients.md) is the original reference for dishes, food tags, the first 10 ingredients and reactions. It was written for Unreal, so ignore its `GE_`, `ASC` and Blueprint notes. Where it disagrees with this file, this file wins.

## The loop

1. In the hub kitchen, drag ingredients into dishes and eat the meal.
2. Go through dungeon rooms, fighting enemies that drop ingredients.
3. Cleared rooms keep sending reinforcements.
4. Extract and keep everything, or die and lose half.
5. Try new combinations, and eventually fight the boss.

There are no fixed recipes. Discovering combinations is the fun.

## Rules

- Each dish changes one action, and the same ingredient does different things in different dishes.
- Slotting takes one from stock, unslotting returns it, and eating uses up everything slotted.
- A new meal replaces the last one. A meal lasts for the run.
- Table, Choice and Prime stack separately. Choice gets no name prefix. Quality scales numbers, never granted effects.
- No magic damage: every enemy attack must be able to miss and be dodged.
- Aim and movement are separate.

## Decided for the first version

- The basic attack is ranged.
- Pepper fits Spice, Garnish and Flavor. Main Dish gives Fire, and Side gives +60 / +90 / +120 speed.
- Fire does 12 damage over 3 seconds. Hitting again restarts it, and it doesn't stack.

## Planned quality curves

| Curve | Table | Choice | Prime |
|---|---|---|---|
| AttackDamage tier 1 | 3 | 5 | 8 |
| AttackDamage tier 2 | 5 | 8 | 12 |
| MaxHealth tier 1 | 10 | 15 | 20 |

## Open questions

1. Vinegar and Garlic each trigger a reaction alone. Suggestion: require two different ingredients.
2. Curdled needs Dairy plus either Acid or Citrus, so reactions need an "any of" option.
3. Oxidized, Fortified and Bitter Finish can't happen with the first 10 ingredients.
4. Does dying cost half of everything, or only what you took and found?
5. Is the boss door in the hub or at the end of the dungeon?
6. Should extra or better Peppers in Main Dish do anything? Fire is on or off, so they add nothing now.
