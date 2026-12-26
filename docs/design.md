# Design

[ingredients.md](ingredients.md) is the original reference for dishes, food tags, the first 10 ingredients and reactions. It was written for Unreal, so ignore its `GE_`, `ASC` and Blueprint notes. Where it disagrees with this file, this file wins.

## The loop

1. In the hub kitchen, put ingredients into dishes and eat the meal.
2. Go through dungeon rooms, fighting enemies that drop ingredients.
3. Cleared rooms keep sending reinforcements.
4. Extract and keep everything, or die and lose half.
5. Try new combinations, and eventually fight the boss.

There are no fixed recipes. Discovering combinations is the fun.

## Rules

- Cooking happens at the hearth in the kitchen: walk up and press E. The practice room has one too, for testing meals. There is no key that opens it from anywhere.
- At the station, clicking a slot lists only what fits it and what each choice does there, and clicking a choice puts it in. Dragging also works. Slots nothing fits are dimmed.
- Each dish changes one action, and the same ingredient does different things in different dishes.
- Slotting takes one from stock, unslotting returns it, and eating uses up everything slotted.
- A new meal replaces the last one. A meal lasts for the run.
- Table, Choice and Prime stack separately. Choice gets no name prefix. Quality scales numbers, never granted effects.
- No magic damage: every enemy attack must be able to miss and be dodged.
- Aim and movement are separate.

## Decided

**Actions**
- Primary attack (left mouse) and secondary (right mouse): whatever weapons you have, see below.
- Dodge (Space): a dash of about 3 tiles through enemies that nothing can hit at first, then a cooldown.
- Potion (Q): heals 30. Any Drink gives one, and Butter and Salt add one each.

**Each dish only changes its own action**
- Main Dish effects go on the primary weapon, and Appetizer effects on whichever secondary you hold. Its damage bonuses work the same way.
- Dessert effects land on enemies you dash through.
- Drink effects work on both attacks for 8 seconds after drinking.
- Plain stats such as health and speed always count.

**Chefs**
- Each chef is a mushroom whose cap is their chef hat, and has their own primary weapon that never changes: Button (Ladle, steady shots), Portobello (Frying Pan, slow, close and strong) and Enoki (Throwing Knives, fast and weak). Everything else about them is the same for now.
- Chefs you aren't playing pass the time in the kitchen, some at tables. Walk up and press E to play as one.

**Secondary weapons**
- Any chef can use any of them: Big Ladle (swing that pushes), Rolling Pin (charge), Pot Lid (comes back) and Pepper Bomb (thrown over crates). You start with the first two.
- Choose one from the stands in the kitchen. Ones you don't own are a dark shape with "???".
- Enemies sometimes drop one: 4% each, or 15% in elite rooms, more often one you don't own. Taking it leaves your old one on the floor.
- Getting out unlocks the one in your hand for good. Dying or quitting loses it, and you go back to the one you brought.

**Effects**
- Fire: 12 damage over 3 seconds. Doesn't stack.
- Poison: up to 4 stacks, each doing 2 damage a second for 4 seconds.
- Acid: the target takes 25% more damage for 4 seconds.
- Heal: the attacker gets back 10% of the hit's damage.
- Frost and Lightning wait for an ingredient that uses them.

**Reactions**
- Need all their tags in one dish, nothing that blocks them, and at least two slotted items that take part. Two Garlics count, one doesn't.
- Curdled needs Dairy plus either Acid or Citrus.
- Pickle can only be made in Dessert, or in Drink with Vinegar and Tomato. Everywhere else, what it needs shares a single slot.
- Oxidized, Fortified and Bitter Finish wait for an ingredient that is Alcohol or Bitter.

**Discovery**
- The station shows "???" until you've eaten that ingredient in that dish. Any quality counts.
- The station's Known combos tab lists every way you know to set off a reaction you've found, using only ingredients you've eaten in that dish. One click puts it in, best quality first.
- A reaction is only announced and shown once you've triggered it.

**Ingredients from enemies** (their numbers are first guesses)
- Tomato is Fruit and Acid, Onion is Allium, Crab is Protein, Peas are Protein and Starch, Corn is Starch and Sweet, Clam is Protein and Mineral, Carrot is Herb and Sweet, and Cheese is Dairy, Fat and Umami. So they set off reactions with what you already have, like Peas with Chili or Onion with Garlic.
- Each follows its enemy a little: Crab gives armor and a blocked hit, and Onion poisons. Peas and Corn are the first that fit Carb.

**Numbers** are in `game/data`. They follow ingredients.md, except that its speed bonuses are multiplied by about 6, since +15 on 600 can't be felt, and Pepper keeps the version built in Unreal (Fire in Main Dish). Chili also adds a little damage in Main Dish, so it isn't the same as Pepper.

**Look**
- 2D, top-down, tile-based pixel art, similar to Binding of Isaac. This replaced the 3D version in December 2026.
- One room fills the screen: 27 x 15 floor tiles inside walls, 32 pixels per tile, drawn at 1x. It was 13 x 7 at 2x, which was too tight for interesting fights. The view is straight. A diagonal one was mocked up and turned down.
- Movement is free, not tile by tile, and the mouse still aims.
- The kitchen is a warm wood and plaster tavern, and the dungeon is stone with torches. A forest could be a second area later.
- Characters are about 45 pixels tall and face 8 ways. They are drawn empty-handed, with weapons as separate pictures. Chefs, enemies and furniture were made with PixelLab; tiles, weapons and ingredients are drawn by script and could still be replaced. Nothing is animated yet.
- **All of this art is a stand-in.** The final look isn't settled. Get the gameplay and combat feeling great before spending effort on art or animation.

**A run**
- Cook in the kitchen, and take the meal into the dungeon through the top door. There's no cooking in the dungeon.
- A floor is 10 rooms that branch out like in Isaac. You can walk back through cleared rooms.
- Doors lock until every enemy in the room is dead.
- What you find goes in a run bag. Extracting keeps all of it. Dying keeps a random half, counted item by item and rounded up. Kitchen stock is always safe.
- The meal ends with the run, either way.
- Practice costs nothing, and its enemies drop nothing.

**Elite rooms**
- Two per floor. One more enemy than usual, and every enemy has 50% more health and hits 40% harder.
- Each enemy drops one more ingredient, with the quality odds of a room 3 deeper.
- Their doors are red with a skull, and they show red on the map, so going in is always a choice.

**Extraction**
- A floor has two ways out. They are dead ends, at least 5 rooms' walk from each other and 2 from the start, and work once the room is cleared.
- The nearer one is right behind an elite room. The farther one is a longer walk, but no elite is on the way.
- The other elite room is an optional detour.
- Numbers: `exits`, `elites` and what starts with them in `balance.json`. Code: `_place_exits` and `_place_elites` in `game/scripts/core/floor_plan.gd`.

**Hits**
- Every weapon has a weight from 0 to 1. Heavier hits freeze the game for a moment, shake the screen more and sound deeper. Knives do none of that, on purpose.
- Every weapon pushes. A light push only slows an enemy down, and a heavy one stops it.
- Damage numbers show on every hit: white normally, yellow for a crit, red on you.
- Defeated enemies are knocked away and burst. The last one in a room gets a longer freeze.
- After getting hurt or blocking, nothing can hurt you for 0.5 seconds, so a group can't hit you all at once.
- Strengths: `game/data/feel.json`, plus `weight` and `push` in `weapons.json`. F5 in practice turns the effects and sounds off to compare. Pushes and the 0.5 seconds stay on, because they're rules.
- Sounds are stand-ins made by script.

**Going deeper** (depth = rooms from the start)
- Enemies get 20% more health per room, and groups get bigger, up to 5.
- Every enemy drops 1 or 2 ingredients, and elites one more. The first is always its own: the one it is named after, except Peas from the Pea Pod, Corn from Popcorn and Cheese from the Rat. The rest come from the pantry.
- The pantry is the first ten ingredients, which you start with. Tomato, Onion, Crab, Peas, Corn, Clam, Carrot and Cheese only come from their enemy, so you go looking for it.
- Drops go from 5% Prime at depth 1 to 40% at depth 5.

**Enemies**
- Each kind has one mechanic to learn, and no two share one. A new enemy needs its own.
- Tomato, the charger: marks a lane that follows you, locks it for the last 0.25 seconds, then rolls until it hits something. If it misses you it crashes and is dizzy for 1.4 seconds, taking 50% more damage. If it hits you there's no opening. Lure it into walls and crates.
- Onion, the layers: sends rings of 8 slow shots, so you stand in a gap. Each third of its health is a layer. Breaking one sets off a ring at once and leaves it smaller and faster, so when and from where you break it matters.
- Crab, the blocker: its claw stops every hit from the front 160 degrees, effects too, and it turns slowly. Get behind it or dash through it. After a snap the claw stays open for 1.3 seconds. The Pepper Bomb and Popcorn hit it from above, and the Pot Lid can hit it on the way back. Blocked hits still push.
- Pea Pod, the spawner: keeps away and lets out 3 peas every few seconds, at most 6 at once. Peas die in one hit and hop at you. They die with the pod and drop nothing.
- Garlic, the protector: never attacks. Nothing can hurt other enemies inside its smell, not even burning. It follows them and shies away from you. Two Garlics don't protect each other.
- Popcorn, the bomber: runs at you, swells for 0.9 seconds and pops, which hurts enemies too. Killing it lights a 0.5 second fuse, and it can still be knocked into others until it pops.
- Egg, the one that comes back: headbutts you. Breaking its shell, even with a huge hit, leaves a yolk with 25 health that crawls away. After 3 seconds it has a new shell with half its health, every time.
- Clam, the timing one: never moves, and nothing gets through while it's shut. It opens for 1.9 seconds to spit a pearl that bounces off two walls. Being on fire keeps hurting it when it shuts.
- Carrot, the burrower: nothing can hit it underground, but you see the dirt move. The floor cracks where you stand, it bursts out there 0.6 seconds later and is stuck for 1.6 seconds. It comes up by itself after 6 seconds.
- Chili, the trail: runs rings around you and leaves fire for 4 seconds. Only the fire hurts. It stops for breath every 4 seconds, and its fire goes out when it dies.
- Rat, the thief: bites, takes a random ingredient from your run bag and runs for a hole on the far side of the room. Caught, it drops that and its own. If it escapes, both are gone. A dodged or blocked bite takes nothing. In practice it only pretends.
- A room has at most three kinds, with one each of Garlic, Pea Pod, Chili and Rat, two each of Crab, Egg, Clam and Carrot, and three Popcorns at most. Tomato, Onion, Crab and Popcorn start at depth 1, Chili at 3 and the rest at 2. The numbers are with each enemy in `balance.json`.
- In practice they take turns, and F6 brings the next one.
- [enemy-ideas.md](enemy-ideas.md) has ideas for more.
- Standing in an enemy never shoves you: you can walk out of it, and overlapping enemies drift apart.

**Saving**
- Stock, discoveries, the current meal, the chef and unlocked weapons are saved in the kitchen. Quitting during a run loses the bag, the meal and a weapon found on the way.

## Not built yet

- Reinforcements, the boss and the recipe book.
- Lemon and Vinegar in Drink should remove bad effects, but nothing puts any on the player yet. For now they only give the potion.

## Open questions

1. Is the boss door in the hub or at the end of the dungeon?
2. Should chefs also differ in health or speed?
3. Should the Mushroom ingredient be renamed, now that the chefs are mushrooms?
4. Should extra or better Peppers in Main Dish do anything? Fire is on or off, so they add nothing now.
