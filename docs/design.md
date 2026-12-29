# Design

[ingredients.md](ingredients.md) is the original reference for dishes, food tags, the first 10 ingredients and reactions. It was written for Unreal, so ignore its `GE_`, `ASC` and Blueprint notes. Where it disagrees with this file, this file wins.

## The loop

1. In the hub kitchen, put ingredients into dishes and eat the meal.
2. Go through dungeon rooms, fighting enemies that drop ingredients.
3. Opening a new room fills some cleared ones again, so the way back stays dangerous.
4. Extract and keep everything, or die and lose half.
5. Try new combinations, and eventually fight the boss.

You can cook anything that fits. Discovering combinations is the fun, and recipes are a bonus on top.

## Rules

- Cooking happens at the hearth in the kitchen: walk up and press E. The practice room has one too, for testing meals. There is no key that opens it from anywhere.
- At the station, clicking a slot lists on the left what fits it, best use first, each marked Form or Flavor. Choosing one puts it in and goes on to the next empty slot you have something for, also in the next dish. Swapping one that was there stays on it. Dragging also works. Slots nothing fits are dimmed.
- On the right it says in sentences what this dish does now, what is asleep and what it needs, and below that every combo you know for it as a card. One click puts a combo in.
- Each dish changes one action, and the same ingredient does different things in different dishes.
- Slotting takes one from stock, unslotting returns it, and eating uses up everything slotted.
- A new meal replaces the last one. A meal lasts for the run.
- Table, Choice and Prime stack separately. Choice gets no name prefix. Quality scales numbers, forms and flavors, never granted effects.
- No magic damage: every enemy attack must be able to miss and be dodged.
- Aim and movement are separate.

## Decided

**Actions**
- Primary attack (left mouse) and secondary (right mouse): whatever weapons you have, see below.
- Dodge (Space): a dash of about 3 tiles through enemies that nothing can hit at first, then a cooldown.
- Potion (Q): heals 30. Any Drink gives one, and Butter and Salt add one each.

**Controller**
- Whatever you touched last counts, and all texts name its buttons. Left stick or d-pad walks, right stick aims, RT and LT attack, A, LB and RB dash, X uses, Y drinks, View is the map and Menu stops the game.
- Aim and movement stay separate. If you leave the right stick alone and don't attack, you look where you walk. Aiming within 10 degrees of an enemy you can see aims right at it, and what is thrown lands there.
- In menus a frame moves from button to button. At the station, pressing A again and again cooks a whole meal.
- Esc or Menu stops the game: full screen, sound and quit. A Steam Deck starts with a full screen.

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
- Chill: up to 5 stacks for 3 seconds, each making an enemy 10% slower to walk and to attack again. Five freeze it solid for 1.2 seconds, and then not again for 3 seconds. Minibosses never freeze and slow down half as much. Only Ice does this.
- Lightning waits for an ingredient that uses it.

**Forms and flavors** (all in `twists.json`, all first guesses)
- They change how you fight, not how much damage you do. They are the main reason to pick an ingredient, and its numbers are a small extra.
- A **form** decides how an attack behaves and has one key moment. A **flavor** decides what happens at that moment. Any form works with any flavor in the same dish, so 13 forms and 25 flavors are 325 attack pairs.
- Forms, in Main Dish or Appetizer: Clam ricochets (each bounce), Peas spreads out (each side hit), Corn makes kills explode (each explosion), Crab adds two claws that snap shut where you aim (each snap), Egg leaves eggs that hatch (each hatching), Mushroom leaves puffballs that pop when an enemy steps on them (each pop), Beetrice's Heart grows flowers that shoot (each of their hits), and Coffee blows a jet of steam that sweeps across where you aim (when it ends). Date rolls a ball that grows on its way through enemies (when it breaks), and Drumstick drums on every third hit (each drumbeat). Almond joins every second hit to the one before with a line of cream (each line), and the Queen's Cherry drops a cherry on the healthiest enemy (each cherry).
- Flavors: Lemon leaves poison, along the way if it's heading somewhere. Vinegar leaves acid, and Chili blue fire. Honey sticks enemies and flies to the nearest other one. Pepper stings enemies and blows them away, each at most every 1.5 seconds. Onion sends out a ring of shots. Butter makes enemies fall and slide into walls, each at most every 2 seconds. Cheese ties enemies together so they share half the damage. Garlic leaves a cloud they run from. Carrot digs on to another enemy. Tomato rolls on through everyone in line. Salt makes the moment happen again, and hits a bit by itself. Captain's Calamari pulls enemies into a whirlpool. Baron's Wine makes them stagger into each other instead of attacking. Fish sticks spines in them, and every third one bursts. Bread sends out balls of dough that hop at the nearest enemy, and hit as one if they meet on the way. Prickly Pear grows cacti that prick and push. Paprika stings, which hurts 2 seconds later. Curry sends off a twister that carries enemies along. Cobra Pepper coils up, gathers everyone in it and burns them. Ginger also hits on your other side. Sugar makes you faster for a moment. Strawberry drops frosting that heals you a little, one at a time and only during a fight. Flour leaves a cloud that your next hit there blows up.
- A form alone works plainly. In an attack, a flavor without a form only has its simple effect, such as burning.
- In Dessert the moment is each dash, and in Side it is every few steps, so flavors always work there. Pepper in Dessert fires your primary instead. Egg in Dessert leaves a ghost that copies your attacks at half power, and flavors happen again when it fades.
- What a flavor does never sets off another moment, and what a form leaves behind never leaves more behind, so nothing goes on forever. There are limits on how many patches, small shots and repeats exist at once.
- They work with every weapon. Quality makes them go further, and the same one twice in a dish adds up, to a limit.
- Lemon alone now poisons and Vinegar alone weakens, so they match their flavors.

**Recipes** (numbers are first guesses, `recipes` in `twists.json`)
- Thirty-six combinations do something found nowhere else. They always work, also if you stumble on one, and other ingredients may be in the dish too.
- Six work in Main Dish and Appetizer: Sticky Shell (Clam, Honey: stuck enemies pull in the next one), Popcorn (Corn, Butter: explosions throw kernels), Crab Melt (Crab, Cheese: claws drag tied enemies together), Deviled Egg (Egg, Chili: fire imps), Stink Garden (Mushroom, Garlic: puffballs throw enemies into each other) and Chowder (Clam, Corn, Lemon: whoever dies in the poison explodes).
- Six need three ingredients in one dish. Main Dish: Bouillabaisse (Clam, Fish, Garlic: each bounce sends out a wave that carries enemies along) and Carbonara (Egg, Flour, Cheese: each hatching pulls everyone near together). Appetizer: Shakshuka (Egg, Tomato, Paprika: kills leave a hot pan, and standing in it you attack 60% faster). Dessert: Crème Brûlée (Egg, Sugar, Chili: a dash puts sugar around you for 3 seconds, which takes one hit and shatters, then not again for 8 seconds). Side: Trail Mix (Almond, Salt, Paprika: after a dash you stay 35% faster until you attack). Drink: Hot Toddy (Lemon, Ginger, Honey: your next five attacks happen twice, the second time at 60%).
- **The Garden.** Ratatouille (Main: Tomato, Onion, Garlic): every fourth hit lands the last three again at half. Roast Carrots (Appetizer: Carrot, Pepper, Salt): a kill leaves a slick, and enemies on it slide into a wall. Pea Soup (Main: Peas, Salt, Pepper): every sixth hit cooks up fog, in which nobody sees you. Honey Cake (Dessert: Honey, Egg, Flour): enemies you dash through are tied together and share 60% of what hurts them. Tomato Salad (Side: Tomato, Salt, Pepper): after a second of standing still your weapons reach half as far again, and nothing drags or throws you. Garden Tonic (Drink: Carrot, Lemon, Honey): the potion also grows a plant that heals whoever stands by it, enemies a bit more.
- **The Caravan.** Curry (Main: Curry, Drumstick, Ginger): hits heat the floor, and the next one nearby makes it erupt. Stuffed Dates (Appetizer: Date, Cheese, Almond): whoever you hit gets a bomb, which grows each time it's handed on by touch. Prickly Pear Sorbet (Dessert: Prickly Pear, Sugar, Lemon): your dash leaves a row of spikes that enemies can't get through. Spiced Nuts (Side: Almond, Curry, Ginger): up to 2.5 times the damage on your next hit after three seconds of walking. Mole (Main: Chili, Coffee, Almond): the first hit on each enemy lands two seconds late, twice as hard, with half of what you did to it since. Mint Tea (Drink: Ginger, Sugar, Lemon): for four seconds after a potion, everyone else and what they throw is half as fast.
- **The Bakery.** Croque Madame (Main: Bread, Cheese, Egg): an enemy you hit melts, and is pressed into one with the next it touches, with three quarters of that one's health. Strawberry Tart (Dessert: Strawberry, Flour, Butter): a dash puts slices on enemies, and the eighth serves them all. Meringue (Dessert: Egg, Sugar, Lemon): the dash is a longer leap, over shots and ledges, and landing pushes. Gingerbread (Side: Ginger, Flour, Salt): every ten tiles you walk in a fight leave a gingerbread you, which enemies go for until three bites are gone. Bread Pudding (Main: Bread, Egg, Honey): what hurt you in the last two seconds comes back with your next hit, three times over. Hot Chocolate (Drink: Strawberry, Coffee, Sugar): a potion you drank in a fight works once more when the room is cleared.
- What these do by themselves never counts as a hit, so none of them sets off itself or another one.
- **The Pressed Pages** need an ingredient with a trait, and the page says which. Sunday Roast (Main: Heirloom Drumstick, Carrot, Onion): a second you follows your path, and copies every attack of both weapons at half strength. Smokehouse (Appetizer: Smoked Fish, Salt, Honey): what dies keeps smoldering, eight at most, and a dash through one or an explosion at one sets off all of them, the nearest first. Affogato (Drink: Dark Roast Coffee, Strawberry, Cheese): time stops for 3 seconds, and everything you hit in that time lands at once as a crit. Kimchi (Side: Fermented Garlic, Chili, Onion): every miniboss room makes all forms and flavors of the meal one level better, five times at most. Leftover Pie (Dessert: a Leftover of anything, Flour, Egg): the first dish you leave empty is the one from your last meal. Forager's Plate (Main: Wild Mushroom, Honey, Peas): after every room two mushrooms offer to turn a flavor of your Main Dish into another, for the rest of the run.
- Their pages are only in a dungeon from a Spore with the modifier that brings the trait. If one is left there, a page is one of them 60% of the time. Until the Mycelium is awake the book doesn't show the chapter, and after that an empty page says which Spore it grows with. From Spore level 6 the guardian always leaves the ingredient with the trait.
- The station uses an ingredient with a trait by itself only if the recipe you click names it. For a Leftover Pie you pick the Leftover yourself.
- The story behind them is in [story.md](story.md): recipes are torn pages of the First Cookbook. What comes after them is planned in [recipe-plan.md](recipe-plan.md).
- A **torn page** tells you about one you don't know: its name, its dish, and all but one ingredient, with a riddle about the last one. It never says what the recipe does. You read it when you touch it, and it's saved at once, so dying or quitting doesn't lose it. Cooking the dish mends the page.
- **Page rooms:** a dungeon has a torn page in 40% of runs, and 4% more often per Spore level, from the third run on and until you have them all. It's in a room off the way to the safe rooms. The map shows it as any other room, but scraps of paper lie in front of its door. Inside everything is dark and grey until its guardian is beaten.
- **Guardians:** the page has taken the shape of an enemy and fights with its own recipe, so you see what it does before you can read it. 600 health, growing with depth like a miniboss, and faster below half. Every attack is shown first. After every third one (Ratatouille's fourth) it's tired for two seconds and takes half more damage. What it threw or left goes with it. It drops an ingredient of its recipe, never the missing one. If you lose, the page can turn up again in a later run.
- The first page is Beetrice's on the first night, always Deviled Egg, because an egg is on the shelf after it. No other miniboss has one.
- After a run, one of the guests may want 2 of an ingredient that only enemies drop. It's shown above their head. For it they tell you a rumor: there is surely a page in the next dungeon, but not where. They wait until you bring it, and take the plainest ones you have.
- The book opens from the cooking station: seven chapters on three sheets, thirty-six pages, each empty, torn, or mended. A whole chapter tells a piece of the story. The station also shows the riddles for the dish you're working on, and the map screen lists pages to mend.
- Every mended page brings something back to the kitchen for good, like flowers or bread. Light falls on the things of a whole chapter.
- Only guardians can throw the player around. A dash protects from that as well.

**Reactions**
- Need all their tags in one dish, nothing that blocks them, and at least two slotted items that take part. Two Garlics count, one doesn't.
- Curdled needs Dairy plus either Acid or Citrus.
- Pickle can only be made in Dessert, or in Drink with Vinegar and Tomato. Everywhere else, what it needs shares a single slot.
- Oxidized (Alcohol and Acid, no Fat) halves the dish, and Fortified (Alcohol and Fat) gives health and healing hits. Only Baron's Wine is Alcohol.
- Bitter Finish (Bitter and Sweet) gives a lot of damage in an attack dish, but slows you down. Only Coffee is Bitter.

**Discovery**
- The station shows "???" until you've eaten that ingredient in that dish. Any quality counts.
- The combo cards list every way you know to set off a reaction or mix you've found, using only ingredients you've eaten in that dish, best quality first. Those you can cook come first, and the others say what is missing.
- Whether an ingredient brings a form or a flavor is always shown, even if you have never eaten it. If a form and a flavor would meet in a dish for the first time, the station says "new with Clam" and what it does. Recipes and reactions stay secret.
- A reaction is only announced and shown once you've triggered it.

**Ingredients from enemies** (their numbers are first guesses)
- Tomato is Fruit and Acid, Onion is Allium, Crab is Protein, Peas are Protein and Starch, Corn is Starch and Sweet, Clam is Protein and Mineral, Carrot is Herb and Sweet, Cheese is Dairy, Fat and Umami, Coffee is Bitter, Fish is Protein and Umami, and Bread is Starch. So they set off reactions with what you already have, like Peas with Chili or Onion with Garlic.
- Each follows its enemy a little: Crab gives armor and a blocked hit, and Onion poisons. Peas and Corn are the first that fit Carb.

**Numbers** are in `game/data`. They follow ingredients.md, except that its speed bonuses are multiplied by about 6, since +15 on 600 can't be felt, and Pepper keeps the version built in Unreal (Fire in Main Dish). Chili also adds a little damage in Main Dish, so it isn't the same as Pepper.

**Look**
- 2D, top-down, tile-based pixel art, similar to Binding of Isaac. This replaced the 3D version in December 2026.
- One room fills the screen: 27 x 15 floor tiles inside walls, 32 pixels per tile, drawn at 1x. It was 13 x 7 at 2x, which was too tight for interesting fights. The view is straight. A diagonal one was mocked up and turned down.
- Movement is free, not tile by tile, and the mouse still aims.
- The kitchen is a warm wood and plaster tavern, and the dungeon is stone with torches. A forest could be a second area later.
- Enemies are about 45 pixels tall and the chefs about 65, and all face 8 ways. They are drawn empty-handed, with weapons as separate pictures. Chefs, enemies, minibosses, weapons, ingredients and furniture were made with PixelLab; so were the tiles, props, doors, icons and portraits. `room_art.gd` draws the rooms. Only the chefs are animated: they breathe, run, dash and flinch. There is base art for one more biome, the Freezer, which nothing in the game uses yet: see enemy-ideas.md.
- Six mushrooms eat in the kitchen and give tips. You can't play as them.
- The kitchen has one floor picture: wide boards that never repeat, flagstones around the hearth and a rug. Practice has the same boards.
- Every door is a gate in the style of the biome you are in, never of the one behind it. Closed it has doors in it, and open it lets light in, red from a dangerous room. All four have the same shape: the ones at the sides and below lie flat against their wall. The opening of an open one is the brightest thing at that wall, so you see it even in grey.
- Where an attack will land, the ground glows. The edge is exact, and a front runs from the middle to the edge and gets there when the attack does. Smells are drifting fog, and flour is powder. Nothing is shown with a plain circle.
- **Art in the old style is a stand-in.** All enemies and minibosses, the rooms of all biomes, the kitchen floor, the gates, the effects of forms and flavors, the mushroom ring and the three tall chefs have the approved look, and so do the Critic and his dining hall. All enemies, all minibosses, the Critic and the chefs are animated. The look: scenery grows out of the walls in groups, rooms have ledges, and the way out is a ring of the Mycelium.

**A run**
- The kitchen is the one place that never changes, apart from upgrades and new chefs. The dungeon is through its left door, practice through the right one, and the big door to the Critic is at the top, open from the first run.
- Cook in the kitchen, and take the meal with you. The only cooking in the dungeon is the stockpot in safe rooms.
- The dungeon is new each run: 18 rooms that branch out from the kitchen, always to its left.
- Walking back into the kitchen ends the run and keeps everything, like a safe room does.
- Doors lock until every enemy in the room is dead.
- What you find goes in a run bag. Extracting keeps all of it. Dying keeps a random half, counted item by item and rounded up. Kitchen stock is always safe.
- The meal ends with the run, either way.
- Practice costs nothing, and its enemies drop nothing.

**Biomes**
- Garden, Shore, Cellar, Spice Desert and Bakery. Each dungeon has three of them, picked at random (`floor.biomes`). Each is one cluster of rooms of random size (at least 4) and shape, anywhere in the dungeon, even right at the entrance. You don't know which one you're walking into: the map only colours rooms you've been in, and you're told the first time you find each.
- Each has its own enemies, its own pantry for extra drops, one safe room and one miniboss at its farthest dead end.
- Garden: Tomato, Carrot, Pea Pod, Chili and Honey, with Pepper, Chili, Honey and Mushroom. Shore: Crab, Clam, Popcorn, Lemon and Pufferfish, with Salt, Lemon and Butter. Cellar: Onion, Garlic, Rat, Egg, Kettle and Dough, with Garlic, Mushroom, Egg and Vinegar. Spice Desert: Cactus, Scarab, Scorpion, Vulture and Twister, with Paprika, Curry and Date, which are only found there. Bakery: Gingerbread, Donut, Cupcake, Croissant and Macaron, with Sugar, Flour and Strawberry, also only found there, and Egg. Every pantry or its enemies give at least two forms.
- All five are grown (`grown_art.gd`), and you know where you are from the walls alone. Garden: a green cave with glowing mushrooms. Bakery: dark flagstones between chocolate and iced cake, lit by candles. Shore: bright wet sand with tide pools between pale sea rocks, coral and wrecks. Cellar: someone lives there. Timbered stone walls with wine racks, bookcases and ladders, and corners to sleep, eat, work and store casks in, two kinds per room. Cold daylight falls in through hatches, against warm candles. Spice Desert: rippled sand between red cliffs and old pillars, with a low sun that throws shadows. Tide pools are only looks. Each has room shapes of its own (`maps`) besides a few shared ones, and its safe room looks like the biome. They are in `biomes.json`, and `_scatter_biomes` in `floor_plan.gd` places them.
- A room fills the whole screen. There is no panel of text: your health, dishes, weapons and bag are small icons in the corners that fade when you walk under them, and the rest is in the world. A ring at your feet fills until you can dash, a bubble is a blocked hit, stars mean an enemy is weak, better ingredients glow, and the screen edge stays red below 30% health. Tab shows the map with your meal, bag and Spore.
- Rooms have 16 shapes, such as a cave, two halls with a passage, a cross and winding paths. None is a plain rectangle. Every shape is used once before one comes back, and miniboss lairs always use the open one.

**The Critic**, the first boss (numbers are first guesses)

- Can be tried at any time once his door is unlocked (see First Night). Going in uses up the meal, like a run. There is no way out until he's beaten. Losing costs only the meal, and says how much health he had left. Winning gives six Prime ingredients and is saved right away. He can be fought again.
- He is a grinning thing with four arms under a silver serving cover, and all he does shows on him: the fork goes up, the knife goes back, he drinks before he spits, rings his bell to send a dish back, closes his lid when nothing hurts him, loses it when he's lost for words, and steams when he's furious.
- He sits behind his table and never moves. Every attack is shown first: a fork with room between its prongs, a knife through where you stand, rings of wine, and a slam if you sit on his lap, never twice in a row.
- He sends back a dish of your meal: it does nothing until you smash its plate, except that its health stays. With all plates gone he's lost for words for 2.5 seconds and takes 50% more damage.
- At each quarter of his health nothing hurts him until the plates are gone, so the best meals can't skip the fight. From half health he sends back two at once. Without a meal there is nothing to send back, and he is never protected.
- He has 5000 health and his attacks cost 26. Meals are weaker than when he was first tuned, so he lasts longer against one. How long still has to be playtested.

**The Mycelium and its Spores** (numbers are first guesses, in `spores.json`)
- The dungeon grows out of a fungus under the kitchen floor. It sleeps until the Critic is beaten for the first time, which also gives the first Spore.
- Plant a Spore at the mushrooms in the kitchen, and the next dungeon grows from it. It's used up when you go in, win or lose. Without one you get the regular dungeon, always. Facing the Critic doesn't use it, and only a boss Spore changes him.
- Levels go up to 10. Enemies have 7, 14, 25, 35 and 50% more health at levels 1 to 5, and 75, 100, 130, 160 and 190% at 6 to 10. They hit 5% harder from level 3, 10% at 5, and then 2% more per level up to 20% at 10, on top of what depth does. From level 6 your armor and all resistances are 10% lower, and 10% more for each level after that, so 50% at level 10. From level 3 there is a third elite room, and two rooms fill again at a time from the start. Each level drops more, and better.
- From level 6 minibosses are furious from the start. From level 8 a Spore has at least two modifiers, and every elite room gets one more of its own (Volatile, Caffeinated or Crowded). At level 10 a Spore always has three.
- Spores above level 5 can't be found until the Critic is beaten with a boss Spore of level 5 or higher.
- A Spore's quality is its number of modifiers: Table 1, Choice 2, Prime 3. Each makes the dungeon harder in one way and better in another. The third one is "???" until you go in.
- Overgrown: at least half the rooms are one biome / its enemies drop more. Restless: twice as many rooms fill again / with full drops. Twin: two minibosses per lair, each with 70% health / both drop their ingredient. Volatile: enemies burst 0.9 seconds after they die, which hurts other enemies too / three times the weapon drops. Famine: no stockpots / better quality. Caffeinated: enemies are 25% faster and rest less, but show their attacks just as long / more drops. Crowded: two more enemies per fight / they all drop something. Uncharted: the map only shows where you are / a Spore in every elite room.
- Feed it up to three ingredients, and it grows more of the biome they come from. A biome you feed it is always one of the three. Better ones pull harder: a biome that is there has about 6 of 18 rooms normally, 7.5 with three Table ones and 9 with three Prime ones. The rest of the map stays secret.
- Every miniboss lair leaves a Spore of the dungeon's level, 30% of the time one higher, and the third lair in a run always gives one higher. Elite rooms leave one 25% of the time. The regular dungeon drops level 1. Dying keeps a random half of the Spores you found, rounded up.

**Percentages on Spores** (`rolls` in `spores.json`, `_roll` in `spore.gd`), after the waystones of Path of Exile 2
- Besides its modifiers, a Spore rolls percentages: one for each modifier, and one more from level 6. So a Prime Spore of level 10 has four. Higher levels roll higher. You see all of them before you plant it.
- Each makes it harder and pays for that by the same roll: more enemy health or speed for more ingredients, more enemy damage or less healing for better quality, more miniboss health for more Spores from elites, lower defenses for more rare ingredients (from level 5), and an element for more traits (from level 6, more ingredients before that).
- An element (fire, cold, lightning, poison or arcane) is damage on top of every hit. There's never more than one before level 9, and two at most.
- Boss Spores roll those that make sense for the Critic, and each leaves one more Prime ingredient.
- Spores from before this have none, and stay as they were.

**Elements and defenses** (`elements.json`)
- Damage has kinds: blunt, fire, cold, lightning, poison and arcane. In a biome with an element, half of a regular hit is that: Shore lightning, Cellar poison, Spice Desert fire, Bakery arcane. The Garden is only blunt. Burning floors, steam and the Volatile blast are all fire, and venom and spikes of the Pufferfish all poison. You're told when you first walk into a biome.
- Seven defenses: armor against blunt, one resistance for each element, and evasion. A percentage off that kind, 75% at most. Below zero you take more.
- They come from Sides and Drinks: an ingredient protects from what lives where it's from. Desert food against fire, Shore food against lightning, Cellar food against poison, Bakery food against arcane. Garden food, which has been through winters, and Ice protect against cold.
- Evasion counts up instead of rolling dice: 25% means every fourth hit misses, and rings around you show that the next one will. 50% at most. Butter, Corn, Peas, Drumstick and Curry in a Side give it. It doesn't help against burning floors and the like.
- In a dungeon from a Spore, elements do more: fire burns on, cold slows you, poison adds up, and lightning strikes again where you were when it hit you, so step off the mark. Resistance makes them shorter too. Arcane goes through a shield everywhere.
- One hit never does more than 75% of your full health, whatever the Spore. Enemies have no resistances, so no meal is ever useless.
- The map screen shows your defenses here, and the Mycelium what they'd be in the planted dungeon.
- By numbers only (no dodging, forms or passives): with Prime food you survive about 4 hits in a regular dungeon, 3 at level 6 and under 2 at level 10. With a Side and Drink against the right two elements that's 6.5, 5 and 2.5.

**Boss Spores** (numbers are first guesses, `boss_mods` in `spores.json`)
- The third miniboss lair in a run always leaves one of the dungeon's level, and the others 20% of the time.
- Planted at the Mycelium like the others, next to one for the dungeon. It makes the next fight with the Critic harder, and is used up when you go in, win or lose.
- He gets 60% of the extra health enemies have at that level, so 6500 at level 5 and 10700 at level 10, and all of the extra damage. From level 6 he is furious from the start.
- Impatient: rests half as long / two more ingredients. Picky: sends back one more dish at a time / another Spore. Crosscut: his knife cuts two ways at once / two more ingredients. Vintage: a ring of wine follows his fork and knife / a weapon, one you don't own if there is one. Flambé: fire burns for 2.5 seconds where his fork came down / two more ingredients. Company: he brings a miniboss with 60% health / it drops its own ingredient.
- Winning leaves one more Prime ingredient for every two levels, a dungeon Spore one level higher, and Prime rare ingredients: 1 from level 5, 2 from level 8 and 3 at level 10.

**Rare ingredients** only drop from level 5, and the last two from level 8: always from a miniboss, 12% from enemies in elite rooms and 3% from others. They come from no biome, so they can't be fed to the Mycelium.
- Ice: the frost flavor chills everyone around the moment.
- Saffron: a form whose moment is each kill, which also heals you a little.
- Truffle Oil: every form and flavor in its dish counts as 1, 2 or 3 levels better. Alone it does nothing in an attack.
- Dark Chocolate: a lot of damage, for 20 to 30 less health. Health never goes below 10.
- Aged Steak: your hits finish enemies below 8, 12 or 16% health. Half that for minibosses, and never the Critic.
- Cinnamon: once per run, you get back up with 25, 35 or 50 health instead of being knocked out.

**Minibosses** (numbers are first guesses)
- Each always drops its own ingredient, found nowhere else, plus the extras of an elite. They can't be shoved, scared or made tipsy, and honey barely holds them. At half health they get furious. They get 10% more health per room of depth, half of what others get.
- Beetrice, Queen of the Garden: rooted. Roots burst from every other row or column, so stand in between. When furious, the rows in between follow right after. Her sprouts heal her until you cut them down. Once all are gone, she can't plant new ones for 10 seconds, so cutting down all three always pays.
- Captain Calamari, Scourge of the Shore: fans out ink, then drags you in for 1.9 seconds and slams everything close. Walk or dash away. After a slam he is stuck for 1.6 seconds and takes 50% more damage.
- Baron Barrel, Lord of the Cellar: throws corks at marked spots, and shows his whole way, bounces included, before he rolls it. Then he's dizzy for 1.9 seconds and takes 50% more damage. When furious he bounces more and spills burning wine at each bounce.
- F7 brings them in practice.

**Rooms fill again** (amounts are first guesses)
- Each time you open a new room, one room you already cleared fills with enemies again, or two once you're 4 or more rooms deep. It's never the room you just left, a safe room or a miniboss's.
- Its doors lock like in any fight. Those enemies drop their own ingredient 40% of the time and nothing else, so clearing rooms again doesn't pay.

**The map**
- The small map stays centred on you, and Tab opens a big one. The game doesn't pause.
- It shows rooms you've been in, doors you haven't taken, and all safe rooms from the start, but not the way to them.
- Rooms you've been in have the colour of their biome. A red dot means enemies, a red frame an elite room or a miniboss, a skull a miniboss, and a white dot is a stockpot with something in it.

**Elite rooms**
- Two per floor. One more enemy than usual, and every enemy has 50% more health and hits 40% harder.
- Each enemy drops one more ingredient, with the quality odds of a room 3 deeper.
- Their gates have a skull and glow red, and they have a red frame on the map, so going in is always a choice.

**Safe rooms**
- Three per dungeon, one in each biome, without enemies. Leave there with everything, or go deeper.
- They are dead ends, at least 4 rooms' walk from each other and 3 from the kitchen.
- The nearest one is right behind an elite room. The others are a longer walk, but no elite is on the way. The other elite room is an optional detour.
- Each has a stockpot for up to three ingredients from your bag. Eaten right away they only heal. Once you've cleared a room, eating them also adds them to your Main Dish for the rest of the run, where they bring their forms and flavors and mix with what's there.
- They start at Table quality, and get better the more rooms you clear, up to Prime. Better ingredients have a head start. Refilled rooms count too.
- What you leave in a pot is lost if the run ends.
- Numbers: `rooms`, `elites`, `refills` and `stew` in `balance.json`. Code: `_place_ends`, `_place_elites` and `refill` in `floor_plan.gd`, and `stew.gd`.

**Hits**
- Every weapon has a weight from 0 to 1. Heavier hits freeze the game for a moment, shake the screen more and sound deeper. Knives do none of that, on purpose.
- Every weapon pushes. A light push only slows an enemy down, and a heavy one stops it.
- Damage numbers show on every hit: white normally, yellow for a crit, red on you.
- Defeated enemies are knocked away and burst. The last one in a room gets a longer freeze.
- After getting hurt or blocking, nothing can hurt you for 0.5 seconds, so a group can't hit you all at once.
- Strengths: `game/data/feel.json`, plus `weight` and `push` in `weapons.json`. F5 in practice turns the effects and sounds off to compare. Pushes and the 0.5 seconds stay on, because they're rules.
- Sounds are stand-ins made by script.

**Going deeper** (depth = rooms from the kitchen)
- Enemies get 20% more health per room, and groups get bigger, from 3 or 4 up to 7. They hit 25% harder than their own number (which is what practice shows), and another 10% per room, up to 50%. How long an attack is shown never changes: dangerous, not unfair.
- A good first meal (Table egg, butter and chili) makes your hits 2.5 times as strong, and what is on the shelf after First Night 1.5 times. Before, it was more than 4 times, and everything died before it could attack.
- Checked with a simple bot that circles, aims perfectly and never dashes: with a first meal it loses about 9 health in the first room and 94 in one four rooms deep. Before, that was 0 and 9.
- Every enemy drops 1 or 2 ingredients, and elites one more. The first is always its own: the one it is named after, except Peas from the Pea Pod, Corn from Popcorn and Cheese from the Rat. The rest come from the biome's pantry.
- The pantry is the first ten ingredients. Tomato, Onion, Crab, Peas, Corn, Clam, Carrot and Cheese only come from their enemy, so you go looking for it.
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
- Cactus, the hedge: throws rows of seeds that grow into small cacti, first behind you, then at your sides, then straight at you, which costs 14. They only block you, break in one or two hits, dry out after 11 seconds and go with the Cactus. Dashes go through.
- Scarab, the ball: pushes a date ball that grows as it goes and stops hits from the front, but those hits wear it down, and breaking it makes the Scarab dizzy. Let it get big and it rolls at you. Hit the rolling ball and it goes back, hurting everyone in its way and making the Scarab dizzy. After letting go it has no ball for 1.8 seconds.
- Scorpion, the late sting: the sting costs 4, and 28 more after 4 seconds, shown as a ring around you. It runs in the meantime. Any hit on that Scorpion, or its death, cures you.
- Vulture, the scavenger: circles you in the air, dives at where you stand and sits there for 1.1 seconds. It prefers ingredients on the floor. Each takes 1 second to eat and makes it bigger, 30% stronger and healthier, up to three. It drops all it ate.
- Twister, the wind: for 4.5 seconds it drags you in, hurts on touch and bends every shot nearby, always the same way round. Then it's out of breath for 2 seconds. Bombs, swings and charges aren't bent.
- Chili Cobra, the desert's miniboss: strikes three times in a row, each at where you are by then. Then its tail coils around you with a gap and closes in. Leave through the gap or dash through, and it's dizzy. Stay and it squeezes. Furious, the gap goes round and strikes leave fire.
- Gingerbread, the mirror: does your steps mirrored, so it comes when you come and steps aside when you do. It marks the spot halfway between you, leaps there, and is stuck for 1.2 seconds. You decide where that is.
- Donut, the bouncer: rolls straight on and gets 20% faster with each wall, for six bounces. Arrows show where it's going, and dots how many are left. Shots from the front or behind fly through its hole, but not once it's dizzy, for 2.2 seconds.
- Cupcake, the healer: throws slow frosting at the friend who is hurt the most, which heals 30. Get in between and it heals you 8 instead. Alone it lobs cherries at you.
- Croissant, the boomerang: flies a loop that passes through where you stood and comes back on the other side. The whole loop is shown. Inside the loop is safe, and it rests 1.3 seconds where it lands.
- Macaron, the pair: two that keep you between them and pull a line of cream tight, which hurts. If one falls, the other brings it back after 3 seconds with half its health, so hurt both evenly. Only one of them drops something.
- Queen Gateau, the Bakery's miniboss: hops on you twice, then hops to the middle and shows which slices of the floor she'll cut, three times. Then she cuts in the same order. Dots over her head count along. After that she's dizzy. Furious there are four, and her hops leave frosting that burns.
- A room has at most three kinds, with one each of Garlic, Pea Pod, Chili and Rat, two each of Crab, Egg, Clam and Carrot, three Popcorns, and one each of Cactus, Vulture and Twister and two Scarabs at most. In the Bakery it's one Cupcake and one Macaron pair, and two of each of the others. Tomato, Onion, Crab and Popcorn start at depth 1, Chili at 3 and the rest at 2. The numbers are with each enemy in `balance.json`.
- Rooms only pick from the kinds of their biome. In practice they take turns, and F6 brings the next one.
- [enemy-ideas.md](enemy-ideas.md) has ideas for more.
- Standing in an enemy never shoves you: you can walk out of it, and overlapping enemies drift apart.

**The web of passives** (`passives.json`, `web.gd`, `passives.gd`)
- One web for all chefs, 33 passives in a triangle. Each chef starts in their own corner, has their own path, and can grow anywhere. Every passive changes how you fight and works with every weapon. There are no small steps of health or damage.
- It opens after the second run, along with the other chefs. Threads on the kitchen floor connect them, and E where they meet opens the web. You can learn, give back and start over there for free.
- Points are shared by all chefs, 12 at most. The first costs 15 and the last 100, 615 together. A cleared room is worth 1 (not one that filled up again), a miniboss 5, a torn page 5 and the Critic 10. Finding out what an ingredient does in a dish is worth 1, a mix 1, a reaction 3 and a recipe 5. Dying keeps it all.
- Marks around your feet count to the fifth attack, and orange ones to the third with Slow Cooker. The weapon glows when the next hit does more, and broken rings around you mean Stand Firm is ready. The map screen lists what you've learned.
- What a passive does by itself never counts as an attack or a hit, so they can't set each other off forever. "Close by" is 2.4 tiles. Minibosses can't be stunned or sent sliding.

| Button: rhythm | |
|---|---|
| Encore | Every fifth attack happens twice. |
| Tempo | Every hit makes you attack a little faster, up to 30%. Getting hurt ends it, and so does a pause of three seconds. |
| Pause | Hold your attacks for a second, and everything the next one hits takes double damage. |
| Offbeat | After a secondary attack, your next three primary attacks come twice as fast. |
| Chorus | Every fifth attack also sends out six small shots around you. |
| Downbeat | Hit the same enemy four times in a row, and it's stunned for a moment. Minibosses are too big for that. |
| Finale | A kill makes your secondary ready again at once. |

| Enoki: moving | |
|---|---|
| Flourish | The first attack after a dash happens twice, the second time weaker. |
| Stride | Walk eight tiles without stopping, and your next hit explodes. |
| Slipstream | Dash through an attack, and your dash is ready again at once. |
| Tailwind | A kill makes your dash ready again, and you're faster for two seconds. |
| Landing | Where your dash ends, everyone near is pushed away and hurt a little. |
| Opening | Dash through an enemy, and your next hit on it is twice as strong. |
| Second Step | You can dash twice in a row. Then the wait is twice as long. |

| Portobello: staying close | |
|---|---|
| Swat | A hit from close by knocks enemy shots around you out of the air. |
| First Bite | Your first hit on each enemy stuns it, if you're close. Minibosses are too big for that. |
| Crust | A kill close by gives you a shield of 5, up to 20. |
| Shoulder | A hit from close by sends an enemy sliding, and running into a wall hurts it a lot. Minibosses don't slide. |
| Payback | After you get hurt, your next hit within three seconds is three times as strong. |
| Stand Firm | Stand still for a second, and the next hit doesn't hurt you, but throws everyone near you back. Works again after eight seconds. |
| Hot Plate | Enemies right next to you burn. |

| Button to Enoki | |
|---|---|
| Waltz | A dash counts as two attacks, and every fifth attack makes your dash ready. |
| Quickstep | Attack during a dash, and that weapon is ready again at once. |
| Swing Time | Dash through an attack, and your next three attacks happen twice, the second time weaker. |

| Enoki to Portobello | |
|---|---|
| Draft | While you dash, enemy shots near you fall out of the air. |
| Bowling | Dashing through enemies hurts them and knocks them aside. |
| Nibble | The first close hit after a dash heals you 3. |

| Portobello to Button | |
|---|---|
| Backhand | Every second primary attack also hits behind you, a little weaker. |
| Tenderize | Stay close to one enemy: every hit in a row does more, up to 60%. Another enemy starts over. |
| Gong | Every fifth attack also shakes the ground around you, which hurts everyone there and pushes them back. |

| The middle, six steps from everyone | |
|---|---|
| Slow Cooker | The forms in your attacks only work on every third one, but then they go far beyond their limit. |
| Raw Food | All your forms and flavors count as one level better, but you have no potions. |
| One Pot | Your Main Dish works for both weapons, but your Appetizer does nothing. |

**Traits** (`traits.json`)
- In a dungeon grown from a Spore, a Prime ingredient can have a trait. Which one depends on the Spore's modifiers: Twin brings Heirloom (counts as two of itself), Volatile Smoked (also counts as Heat, for reactions), Caffeinated Dark Roast (also counts as Bitter), Famine Fermented (starts like Table and gets a level better with every three rooms you clear, up to two beyond Prime), Restless Leftover (comes back as a plain Prime one after you eat it) and Overgrown Wild (brings another flavor in every room, except in a Drink). Any other modifier can bring all of them.
- The chance on a Prime drop is 1% at level 1, 4% at level 5, 10% at level 6 and 30% at level 10. Minibosses from level 6 always leave one. The Critic from a boss Spore of level 6 or higher offers three, and you take one.
- They glow in their own color on the floor, in the bag and at the station, where they come before the plain ones of the same ingredient and say what they do. Combos, wishes and the Mycelium never use one up. You have to pick it yourself.
- A stockpot keeps a trait once the ingredient has simmered up to Prime.

**Better food from what you have** (`refine` in `balance.json`)
- Reducing: at the station, "3 > 1" on an ingredient's card cooks three of one quality down into one of the next: three Table make a Choice, three Choice a Prime. It never takes food with a trait, and there is no way back.
- You learn it by beating your first miniboss, even if you die after that. A message in the kitchen tells you.
- The Curing Table, next to the Mycelium: three plain Primes of the same ingredient and a Spore become one with a trait. The Spore's modifiers decide which, like in a dungeon, and with several it's one of theirs at random. A secret modifier counts too, but the table only says "???".
- It needs a Spore of level 6 or higher, so a pile of easy ones doesn't buy everything. Boss Spores don't work, and a planted one has to be dug up first. The table is there once levels 6 to 10 are open. What it makes is saved at once.
- If Prime gets too common, make reducing four to one before anything else.
- The table is drawn in code, as a stand-in.

**Stations with a minigame** (`benches.json`, `bench_menu.gd`, one `bench_*.gd` each)
- The hearth stays the quick way to cook. Five stations cook one dish better, if you're good at it. The first time you beat a biome's miniboss in a dungeon grown from a Spore, it leaves the station of that biome. It's yours at once, even if you die.

| Station | Dish | Miniboss of | What you do |
|---|---|---|---|
| Grill | Main Dish | Spice Desert | flip each piece twice, right when it's gold |
| Cutting Board | Appetizer | Shore | chop as each ingredient passes the knife |
| Cake Stand | Dessert | Bakery | drop swinging layers straight on top of each other |
| Wok | Side | Garden | move to catch what you tossed, in the middle |
| Tap | Drink | Cellar | hold to pour, and let go before the line, because foam turns into drink |

- A dish becomes Plain (as from the hearth), Good (+5%), Great (+10%) or Perfect (+15%, and its forms and flavors count one level higher). The percentage is on its numbers and how long its effects last. What is bad about a dish doesn't grow.
- You choose ingredients at the hearth, then cook the dish at its station, or with the button next to it at the hearth. Then you eat everything together.
- One try per dish. It counts as Plain from the moment you start and is saved then, so quitting doesn't help. A cooked dish can't be changed, only thrown out, which loses its ingredients.
- Practice is always free. In the practice room, F3 also gives you all stations.
- The numbers aim for this: someone with normal timing gets Perfect about half the time, and hammering the button gets you Good at most.
- They are drawn in code, and the stations are props on a drawn table, as stand-ins.

**Weapon parts** (heads in `weapons.json`, the rest in `parts.json`, `grindstone_menu.gd`)
- The primary still belongs to the chef, but you find and make what it's made of: a head (what the attack does, per chef), a handle (how you use it) and a temper (its element), both shared by all chefs. None is just better: each has a price, or is only better at something.

| Chef | Heads you can find |
|---|---|
| Button | Slotted Ladle: three short streams. Deep Ladle: hold to fill it, for one huge glob that splashes. Gravy Ladle: shots curve in to where you point, by turns from each side |
| Portobello | Griddle: a wide sweep, no push. Skillet: hold to wind up, then leap to where you point and slam. Wok: throws enemy shots back |
| Enoki | Cleaver: one heavy blade that hits on the way there and back, and there is no other until you have it again. Skewers: go through everyone, but slower. Knife Fan: five at once, very close |

- Handles: Long (a third further, 20% slower), Short (attacks 16% sooner, but reaches 38% less far), Heavy (stuns each enemy at most every 3 seconds, never minibosses, and you walk 40% slower while attacking), Balanced (an attack within a second after a dash always crits, no other ever does).
- Tempers: Fire burns, Cold slows, Lightning does 35% to one more enemy, Poison adds up, and half of an Arcane hit goes through guards and shells. They're on top of what food does.
- Letting go early makes a weapon you hold weaker, down to a small tap. What repeats an attack repeats it as strong as it was.
- Heads come from minibosses (40%) and always from guardians, handles from elite rooms (35%). Not from rooms that filled again, nor in First Night. You get ones your chef can use, until you have all of those. Touch one and it's yours, even if you die.
- A temper is made of 5 Primes without a trait that protect from its element, and a Spore with that element among its percentages. Boss Spores don't work.
- A part you already have becomes one iron. Any head costs 3 and any handle 2, so luck never blocks you.
- The grindstone is in the kitchen from your first part on. Swapping is free, but not during a run. It saves at once.
- Measured against one enemy that stands still, no head does more than about a quarter more or less damage than the one its chef starts with. Against a group they differ a lot, on purpose. How it feels to play them is not tested by people yet.
- All pictures of parts and the grindstone are stand-ins.

**Your own page, the Host and the Long Table**, the end that goes on (`own_page.json`, `own_page.gd`)
- Once all 36 recipes are mended, the book has a last, blank sheet. You choose a dish, three ingredients that fit it together (no rare ones, and not a recipe there is), and two recipes. The first works fully, the second at half strength. Its name is half of each.
- What a recipe does happens in the dish it belongs to, whatever dish your page is: a Side can bring back the Main Dish's Popcorn. "Half" is set per recipe, because half of a number often makes no sense (`half`). If you cook the real recipe as well, that one counts. Only one own page works at a time, the newest in the meal.
- Writing asks twice, and the Host has the page at once. You can't cook it, or write another, until you've won it back. While they have it, the big door leads to them. With a boss Spore planted it leads to the Critic.
- The Host fights with your page: the attack of the first recipe's guardian, then the second's with half the damage, then your three ingredients thrown at you, then they're tired. Above their head is what comes next.
- When tired, they drop the page. It lies there for 5 seconds. Touch it, and for 11 seconds it works for you as if you had cooked it, and they can only throw ingredients. Then it's called back. So strong pages are strong for whoever holds them.
- They start at level 5, like a boss Spore of that level, and go up one with each win, to 10. Losing costs the meal, not the page. It never opens Spore levels.
- After the first win the Long Table stands in the kitchen. A course is five rooms in a row in one biome: two fights, an elite room, a safe room with a stockpot, and one of your own pages as a guardian. Then a ring leads on to the next course. You can only go home from a safe room.
- Course 1 is a Spore of level 1 with random modifiers (never Twin), course 10 of level 10. After that each adds 15% health and 8% damage, without end. You keep health and meal between courses, and get new potions.
- Each course ends with a Prime with a trait, and a rare ingredient from the level those start at. The most courses in one night are saved at once, and are on the cover of the book.
- In practice F9 mends the whole book, to try this. It asks twice, and keeps the save from before next to it (`save_before_ending.json`).
- First guesses, not played by people yet: the Host's 3400 health and 22 damage, all halves, and how fast courses get harder. The Host (your chef in purple) and the table are stand-ins.

**First Night**, how a new game starts (`opening.json`, `FloorPlan.first_night`)
- The kitchen is dark and cold, the pantry empty, and only the left door is open. Behind it are always the same five rooms in a row, each about one thing: a Tomato to shoot and sidestep, two walls of fire to dash through, a fight with three enemies that leaves the first ingredients, a safe room to leave from, and Beetrice, who will probably win.
- All teaching is on the floor, one thing at a time, and moves on once you've done it (`steps.gd`, with the steps in `opening.json`). It starts with the four walking keys, which light up when pressed. Then: hit the Tomato, let it hit a wall, hit it while it's dizzy; dash, wait for the ring; push, defeat, pick up, look at the map; step into the mushroom ring, then choose; cut down sprouts, stand between the roots.
- An arrow points at the next door as soon as you can use it, and back home after Beetrice.
- It's over once you've seen the safe room and got home, dead or alive. Before that, it starts again.
- Then the kitchen opens up, one run at a time, won or lost: after the first the hearth is lit, with four ingredients on the shelf, and practice opens. After the second the other chefs, the weapon stands, the guests and the web of passives are there. After the third the Critic's door is unlocked.
- Enter, twice, skips it in the cold kitchen. Then everything is open, with one Table of each pantry ingredient. Saves from before there was a First Night have everything open too.

**Saving**
- Stock, discoveries, the current meal, the chef, passives, weapon parts, whether you can reduce, stations, cooked dishes and unlocked weapons are saved in the kitchen. Quitting during a run loses the bag, the meal and a weapon found on the way.

## Not built yet

- Lemon and Vinegar in Drink should remove bad effects, which there are now, from elements. For now they only give the potion and a resistance.

## Open questions

1. (Answered: the boss door opens after the third run of a new game.)
2. Should chefs also differ in health or speed?
3. Should the Mushroom ingredient be renamed, now that the chefs are mushrooms?
4. Should extra or better Peppers in Main Dish do anything? Fire is on or off, so they add nothing now.
5. Do the stockpot and the refill amounts feel right? Both were suggestions, built without a firm yes.
