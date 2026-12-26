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

## Decided

**Actions**
- Primary attack (left mouse): a shot. Secondary (right mouse): a close swing that pushes enemies back.
- Dodge (Space): a dash of about 3 m through enemies that nothing can hit at first, then a cooldown.
- Potion (Q): heals 30. Any Drink gives one, and Butter and Salt add one each.

**Each dish only changes its own action**
- Main Dish effects go on shots, and Appetizer effects on swings. Its damage bonuses work the same way.
- Dessert effects land on enemies you dash through.
- Drink effects work on both attacks for 8 seconds after drinking.
- Plain stats such as health and speed always count.

**Effects**
- Fire: 12 damage over 3 seconds. Doesn't stack.
- Poison: up to 4 stacks, each doing 2 damage a second for 4 seconds.
- Acid: the target takes 25% more damage for 4 seconds.
- Heal: the attacker gets back 10% of the hit's damage.
- Frost and Lightning wait for an ingredient that uses them.

**Reactions**
- Need all their tags in one dish, nothing that blocks them, and at least two slotted items that take part. Two Garlics count, one doesn't.
- Curdled needs Dairy plus either Acid or Citrus.
- Pickle can only be made in Dessert for now, because Lemon and Vinegar share a single slot everywhere else.
- Oxidized, Fortified and Bitter Finish wait for an ingredient that is Alcohol or Bitter.

**Discovery**
- The station shows "???" until you've eaten that ingredient in that dish. Any quality counts.
- A reaction is only announced and shown once you've triggered it.

**Numbers** are in `game/data`. They follow ingredients.md, except that its speed bonuses are multiplied by about 6, since +15 on 600 can't be felt, and Pepper keeps the version built in Unreal (Fire in Main Dish). Chili also adds a little damage in Main Dish, so it isn't the same as Pepper.

## Not built yet

- Mushroom in Appetizer and Egg in Dessert work per room, so they wait for rooms.
- Lemon and Vinegar in Drink should remove bad effects, but nothing puts any on the player yet. For now they only give the potion.
- None of the first 10 ingredients fits Carb.

## Open questions

1. Does dying cost half of everything, or only what you took and found?
2. Is the boss door in the hub or at the end of the dungeon?
3. Should extra or better Peppers in Main Dish do anything? Fire is on or off, so they add nothing now.
