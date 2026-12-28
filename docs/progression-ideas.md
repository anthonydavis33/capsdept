# Progression ideas, on paper

From the first tester's feedback. **Nothing here is built or decided.** What is decided is in [design.md](design.md). All names and numbers are first guesses.

| Idea | Verdict | Size | Order |
|---|---|---|---|
| Recipes and tomes | Yes. Six secret mixes already work this way | medium | 1 |
| Levels and passives | Yes, per chef, and as choices instead of bigger numbers | medium | 2 |
| Cooking minigame | Yes, if it's one short moment per meal that you can skip | small | 3 |
| Modifiers instead of tiers | Not for all food. Maybe only on Prime. Test on paper first | large | 4 |

## 1. Recipes and tomes

**The catch.** design.md says "There are no fixed recipes. Discovering combinations is the fun." If a list of recipes is the best way to cook, people look it up and stop trying things.

**So** a recipe is a bonus on top of free cooking: three exact ingredients in one exact dish, with an effect found nowhere else. It works whether or not you know it, like the special mixes do now (Sticky Shell, Popcorn, Crab Melt, Deviled Egg, Stink Garden, Chowder). Those six become the first recipes.

**Tomes** are how you hear about them. A tome is a page with the name, the dish and two of the three ingredients. The last one is a riddle ("something that cries when cut"). Cooking it right fills in the page for good.

- Minibosses leave one in their lair, elite rooms sometimes, and guests in the kitchen give one for a favor.
- Safe at once when picked up, even if you die. A bad run still gives you something.
- The same book can later hold enemy notes, chef techniques (see 2) and Spore lore.

Six new ones. All of them fit the slots that exist:

| Recipe | Dish | Ingredients | What it does |
|---|---|---|---|
| Bouillabaisse | Main Dish | Clam, Fish, Garlic | each bounce sends out a wave that carries enemies along |
| Carbonara | Main Dish | Egg, Flour, Cheese | each hatching pulls everyone near it together |
| Shakshuka | Appetizer | Egg, Tomato, Paprika | kills leave a hot pan. Standing in it, you attack faster |
| Crème Brûlée | Dessert | Egg, Sugar, Chili | a dash leaves a sugar shell that takes one hit for you, then shatters |
| Trail Mix | Side | Almond, Salt, Paprika | after a dash you stay fast until you attack |
| Hot Toddy | Drink | Lemon, Ginger, Honey | the potion also copies your next five attacks |

## 2. Levels and passives

**The catch.** Spores already make the game harder in steps. Levels that add health and damage would cancel that out, and make First Night-style danger go away by itself.

**So** each chef has ranks, and each rank is a choice between two ways to fight. That also fixes something else: today the three chefs only differ in their weapon.

- Five ranks per chef: 15 choices, 30 passives. Swap them for free in the kitchen.
- Experience comes from rooms, minibosses and, most of all, from discovering things. Dying keeps it.

Rank 1, as an example:

| Chef | This | Or this |
|---|---|---|
| Button | every fifth shot goes through enemies | shots fly on after a kill |
| Portobello | the pan knocks shots back | a swing right after a dash hits all around you |
| Enoki | knives stick, and a dash pulls them back out | standing still, you throw two at once |

## 3. Cooking minigame

**The catch.** You cook before every run. What is fun once is a chore the thirtieth time, and if it makes you stronger, skipping it feels wrong.

**So** it's one moment of about six seconds for the whole meal, when you press Eat:

- A pan sizzles. One marker per dish you cooked, so one to five. Press the button as each one turns golden.
- A hit makes that dish **hot**: its forms and flavors count as one level better for your first five rooms.
- A miss does nothing. Your meal is never worse than it is today.
- Holding the button skips it.
- Later: chefs or upgrades that make the golden moment longer.

## 4. Modifiers instead of tiers

**The numbers.** There are 42 ingredients in 3 tiers, so 126 different things can be in your pantry. With 8 modifiers instead of tiers that is 336. You already combine 14 forms with 26 flavors in five dishes, and the station lists every kind apart.

**What tiers do now.** Drops get better with depth, stockpots simmer food up to Prime, Spores pull harder with better food, and combos use your best one first. Without tiers, all four need a new rule.

**So** if it's built, keep Table and Choice as they are, and give only **Prime** food one trait. It's rare, so the pantry stays readable, and finding one means something. A trait bends a rule and never adds a number:

| Trait | What it does |
|---|---|
| Heirloom | counts as two of itself |
| Smoked | also counts as Heat, for reactions |
| Pickled | also counts as Acid, for reactions |
| Fermented | starts like Table and gets better with every three rooms you clear |
| Wild | brings a different flavor in every room |
| Frozen | comes back to your pantry once after you eat it |

**The paper test**, about 20 minutes, without any code:

1. Write 15 ingredients you like on cards, and cook a Main Dish and a Dessert from them.
2. Put a random trait on four of the cards, and cook again.
3. Do this five times.

If the traits changed what you cooked in at least three of the five, they're worth building. If you mostly thought "nice, a bonus", they're only extra reading.
