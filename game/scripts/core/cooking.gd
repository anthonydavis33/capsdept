extends RefCounted
## Stock, station slots and the eaten meal. No UI or scene code in here.
## Every change is a single step, so an item is always in exactly one place.

const Data := preload("res://scripts/core/data.gd")
const Recipe := preload("res://scripts/core/recipe.gd")
const OwnPage := preload("res://scripts/core/own_page.gd")

const DOES := {"main_dish": "your attacks", "appetizer": "your secondary attacks", "dessert": "your dashes", "side": "your steps", "drink": "your potion"}

signal changed
signal eaten
signal improved  # the meal does more or less than before, from a stockpot or a dish that was sent back

var stock: Dictionary[String, int] = {}
var slotted: Dictionary[String, String] = {}  # slot -> item
var meal: Dictionary[String, String] = {}  # slot -> item, what is active now
var extras: Array[String] = []  # in the Main Dish without a slot, until the run ends
var known: Dictionary[String, bool] = {}  # "pepper/main_dish", once eaten there
var known_reactions: Dictionary[String, bool] = {}
var new_reactions: Array[String] = []  # first seen in the current meal
var known_mixes: Dictionary[String, bool] = {}  # see Data.all_mixes
var new_mixes: Array[String] = []
var pages: Dictionary[String, bool] = {}  # recipes you've found the torn page of
var _active := {}  # Recipe.totals of the meal
var sent_back: Array[String] = []  # dishes that do nothing for now
var _combos := {}  # dish -> what known_combos found
var _combos_for := []  # how much was known then
var rooms := 0  # cleared since this meal was eaten, for what is Fermented
var wild := {}  # slot, or the number of an extra -> the flavor that a Wild ingredient brings in this room
var benches: Array[String] = []  # dishes you have the station with a minigame for
var cooked: Dictionary[String, int] = {}  # slotted dishes that were cooked there -> how well
var served: Dictionary[String, int] = {}  # the same for the meal
var reducing := false  # three into a better one, once you have beaten a miniboss
var pressed := false  # the Mycelium is awake, so the book shows the pages that only it has
var last_meal: Dictionary[String, String] = {}  # what you ate before, for a Leftover Pie
var last_served: Dictionary[String, int] = {}
var kept := ""  # the dish that is still from then
var risen := 0  # levels from Kimchi
var foraged: Dictionary[String, String] = {}  # flavors of the Main Dish that became others
var own_pages: Array[Dictionary] = []  # that you wrote and won back, see own_page.gd
var taken := {}  # the one that the Host has, or {}
var held := {}  # one that works without cooking it, while you have it in your hands
var own := {}  # the one that works now
var _granted: Array[String] = []  # recipes that only work because of it
var _lent: Array[String] = []  # dishes that only it brings something to
var _halved := {}  # recipe -> its rules at half strength
var one_pot := false  # the passives in the middle of the web, see bend
var raw := 0
var slow := false


func add(item: String, amount: int = 1) -> bool:
	if amount <= 0 or not Data.is_item(item):
		return false
	stock[item] = count(item) + amount
	changed.emit()
	return true


## For something else than cooking.
func remove(item: String) -> bool:
	if count(item) < 1:
		return false
	_take(item)
	changed.emit()
	return true


func count(item: String) -> int:
	return stock.get(item, 0)


## Whether enough of it can be cooked down into one of the next quality. Never one with a trait.
func can_reduce(item: String) -> bool:
	return reducing and Data.trait_of(item) == "" and Data.quality_of(item) < 3 and count(item) >= int(Data.balance.refine.reduce)


## Returns the better one, or "".
func reduce(item: String) -> String:
	if not can_reduce(item):
		return ""
	for i in int(Data.balance.refine.reduce):
		_take(item)
	var better := Data.make_item(item.get_slice(":", 0), Data.quality_of(item) + 1)
	stock[better] = count(better) + 1
	changed.emit()
	return better


## Stock to slot. Whatever was in the slot goes back to stock.
func place(item: String, slot: String) -> bool:
	if count(item) < 1 or not Data.fits(item, slot) or is_cooked(slot):
		return false
	_take(item)
	if slotted.has(slot):
		_give_back(slotted[slot])
	slotted[slot] = item
	changed.emit()
	return true


## Slot to slot. Swaps if the target is taken, as long as both items fit.
func move(from: String, to: String) -> bool:
	if from == to or not slotted.has(from) or not Data.fits(slotted[from], to) or is_cooked(from) or is_cooked(to):
		return false
	var item := slotted[from]
	if slotted.has(to):
		if not Data.fits(slotted[to], from):
			return false
		slotted[from] = slotted[to]
	else:
		slotted.erase(from)
	slotted[to] = item
	changed.emit()
	return true


## Slot back to stock.
func take_out(slot: String) -> bool:
	if not slotted.has(slot) or is_cooked(slot):
		return false
	_give_back(slotted[slot])
	slotted.erase(slot)
	changed.emit()
	return true


func is_cooked(slot: String) -> bool:
	return cooked.has(Data.dish_of(slot))


## What is slotted for one dish.
func slotted_in(dish: String) -> Array[String]:
	var items: Array[String] = []
	for slot in Data.slots:
		if Data.dish_of(slot) == dish and slotted.has(slot):
			items.append(slotted[slot])
	return items


func can_cook(dish: String) -> bool:
	return dish in benches and not cooked.has(dish) and not slotted_in(dish).is_empty()


## From here on the dish is what it is, so there is one try. It counts as plain until it's finished.
func begin_cooking(dish: String) -> bool:
	if not can_cook(dish):
		return false
	cooked[dish] = 0
	changed.emit()
	return true


func finish_cooking(dish: String, result: int) -> void:
	if cooked.has(dish):
		cooked[dish] = clampi(result, 0, Data.benches.results.size() - 1)
		changed.emit()


## The only way to change a cooked dish. Its ingredients are gone.
func throw_out(dish: String) -> void:
	if not cooked.has(dish):
		return
	cooked.erase(dish)
	for slot: String in slotted.keys():
		if Data.dish_of(slot) == dish:
			slotted.erase(slot)
	changed.emit()


## How good a score from 0 to 1 is.
static func result_of(score: float) -> int:
	var best := 0
	for i in Data.benches.results.size():
		if score >= Data.benches.results[i].from:
			best = i
	return best


static func result_text(result: int) -> String:
	var about: Dictionary = Data.benches.results[result]
	if about.percent == 0:
		return "Plain: like from the hearth"
	return "%s: %d%% better" % [about.name, about.percent] + (", and forms and flavors one level higher" if about.levels > 0 else "")


## The meal before this one, from a save.
func restore_last(old_meal: Variant, old_served: Variant) -> void:
	if old_meal is Dictionary:
		for slot: String in old_meal:
			if old_meal[slot] is String and Data.fits(old_meal[slot], slot):
				last_meal[slot] = old_meal[slot]
	if old_served is Dictionary:
		for dish: String in old_served:
			last_served[dish] = _some_result(old_served[dish])


## Cooked dishes and how good the meal is, from a save. They come after everything else.
func restore_cooked(dishes: Variant, how_good: Variant) -> void:
	if dishes is Dictionary:
		for dish: String in dishes:
			if not dishes[dish] is Dictionary or not dishes[dish].get("items") is Dictionary:
				continue
			for slot: String in dishes[dish].items:
				if Data.dish_of(slot) == dish and Data.fits(dishes[dish].items[slot], slot):
					slotted[slot] = dishes[dish].items[slot]
					cooked[dish] = _some_result(dishes[dish].get("result"))
	if how_good is Dictionary:
		for dish: String in how_good:
			if meal.keys().any(func(slot: String) -> bool: return Data.dish_of(slot) == dish):
				served[dish] = _some_result(how_good[dish])
	_work_out()
	improved.emit()
	changed.emit()


static func _some_result(from: Variant) -> int:
	return clampi(int(from), 0, Data.benches.results.size() - 1) if from is float or from is int else 0


## Uses up everything slotted. The new meal replaces the old one.
func eat() -> bool:
	if slotted.is_empty():
		return false
	if not meal.is_empty():
		_remember_meal()
	meal = slotted
	slotted = {}
	served = cooked
	cooked = {}
	for item: String in meal.values():
		if Data.trait_of(item) == "leftover":
			_give_back(Data.make_item(item.get_slice(":", 0), 3))
	sent_back.clear()
	extras.clear()
	_start_over()
	_keep_a_dish()
	_discover()
	eaten.emit()
	changed.emit()
	return true


## What grows during a run.
func _start_over() -> void:
	rooms = 0
	wild.clear()
	kept = ""
	risen = 0
	foraged.clear()


func _remember_meal() -> void:
	last_meal = meal.duplicate()
	last_served = served.duplicate()


## With a Leftover Pie, the first dish that you left empty is the one from before.
func _keep_a_dish() -> void:
	var now := Recipe.totals(meal, [])
	var page := _cooked_page()
	var is_baked: bool = now.has("dessert") and "leftover_pie" in now.dessert.mixes
	if not is_baked and "leftover_pie" not in [page.get("first"), page.get("second")]:
		return
	var plain: bool = not is_baked and page.second == "leftover_pie"
	for dish: Dictionary in Data.dishes:
		var old: Array = last_meal.keys().filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish.id)
		if now.has(dish.id) or old.is_empty():
			continue
		kept = dish.id
		for slot: String in old:
			meal[slot] = Data.make_item(last_meal[slot].get_slice(":", 0), 1) if plain else last_meal[slot]
		if last_served.has(dish.id) and not plain:
			served[dish.id] = last_served[dish.id]
		return


## A miniboss room was cleared. Returns whether that made the meal better.
func ferment() -> bool:
	if not has_mix("side", "kimchi") or risen >= int(recipe("kimchi").most):
		return false
	risen += 1
	_work_out()
	improved.emit()
	changed.emit()
	return true


## For a Forager's Plate: {"from": flavor, "to": [two others]}, or {} without a flavor to change. What a
## Wild one brings changes anyway, so it's never that.
func forage(rng: RandomNumberGenerator) -> Dictionary:
	var own := flavors("main_dish").filter(func(id: String) -> bool: return id not in wild.values())
	if own.is_empty():
		return {}
	var others: Array[String] = []
	for id: String in Data.ingredients:
		var flavor := Data.flavor_of(id, "main_dish")
		if flavor != "" and id not in Data.rare() and flavor not in others and flavor not in flavors("main_dish"):
			others.append(flavor)
	var first: String = others.pop_at(rng.randi() % others.size())
	return {"from": own[rng.randi() % own.size()], "to": [first, others[rng.randi() % others.size()]]}


func turn_flavor(from: String, to: String) -> void:
	var has_turned := false
	for id in foraged:
		if foraged[id] == from:
			foraged[id] = to
			has_turned = true
	if not has_turned:
		foraged[from] = to
	new_reactions.clear()
	_work_out()
	new_mixes = _learn_mixes()
	improved.emit()
	changed.emit()


## Joins the meal for the rest of the run, on top of what is in the slots.
func add_extras(items: Array[String]) -> void:
	extras.append_array(items)
	_discover()
	improved.emit()
	changed.emit()


## Works out what the meal does, and remembers everything in it that is new.
func _discover() -> void:
	_work_out()
	for slot in meal:
		known[_known_key(meal[slot], slot)] = true
	for item in extras:
		known[_known_key(item, "main_dish")] = true
	new_reactions.clear()
	new_mixes = _learn_mixes()
	for dish: String in _active:
		for reaction: String in _active[dish].reactions:
			if not known_reactions.has(reaction):
				known_reactions[reaction] = true
				new_reactions.append(reaction)


func _work_out() -> void:
	var here: Array[String] = []
	for item in extras:
		here.append(ripe(item, rooms))
	_active = Recipe.totals(_ripe(meal, rooms), Data.reactions.keys(), here, _gifts(), raw + risen, served, foraged)
	_open_page()


## The newest page of your own that is in the meal, or {}.
func _cooked_page() -> Dictionary:
	for i in range(own_pages.size() - 1, -1, -1):
		var page := own_pages[i]
		if page.ingredients.all(func(id: String) -> bool:
				return meal.keys().any(func(slot: String) -> bool: return Data.dish_of(slot) == page.dish and meal[slot].get_slice(":", 0) == id)):
			return page
	return {}


## Adds what its two recipes do, each in the dish where it works, whatever dish the page is.
func _open_page() -> void:
	own = held if not held.is_empty() else _cooked_page()
	_granted.clear()
	_lent.clear()
	_halved.clear()
	if own.is_empty():
		return
	for i in 2:
		var id: String = own.first if i == 0 else own.second
		if _active.values().any(func(dish: Dictionary) -> bool: return id in dish.mixes):
			continue  # it's cooked as well, and that counts
		if i == 1:
			_halved[id] = OwnPage.half(id)
		_granted.append(id)
		_grant(id, int(Data.own_page.levels[i]))


func _grant(id: String, level: int) -> void:
	var rules: Dictionary = Data.twists.recipes[id]
	var dish := _source(rules.get("dish", own.dish if own.dish in ["main_dish", "appetizer"] else "main_dish"))
	if not _active.has(dish):
		_active[dish] = {"stats": {"potion_charges": 1.0} if dish == "drink" else {}, "grants": [], "forms": {}, "flavors": {}, "mixes": [], "lasting": 1.0, "reactions": []}
		_lent.append(dish)
	var there: Dictionary = _active[dish]
	for form: String in rules.get("forms", Data.own_page.brings.get(id, [])):
		there.forms[form] = there.forms.get(form, 0) + level
	for flavor: String in rules.get("flavors", []):
		there.flavors[flavor] = there.flavors.get(flavor, 0) + level
	for mix: String in Recipe.mixes(there.forms, there.flavors) + ([id] as Array[String]):
		if mix not in there.mixes:
			there.mixes.append(mix)


## The numbers of a recipe as it is in your meal. Always ask this, because it may be at half strength.
func recipe(id: String) -> Dictionary:
	return _halved.get(id, Data.twists.recipes[id])


## The whole book is mended, so its last page is yours. One at a time: the Host has to give it back.
func can_write() -> bool:
	return is_whole() and taken.is_empty()


func is_whole() -> bool:
	return recipes_cooked() == Data.twists.recipes.size()


## Returns why not, or "". It's gone at once.
func write(page: Dictionary) -> String:
	if not can_write():
		return "Not yet."
	var why := OwnPage.problem(page, own_pages)
	if why == "":
		taken = page
		changed.emit()
	return why


func win_page() -> void:
	if not taken.is_empty():
		own_pages.append(taken)
		taken = {}
		changed.emit()


## In your hands it works without cooking. {} lets go of it.
func hold_page(page: Dictionary) -> void:
	if held == page:
		return
	held = page
	_work_out()
	improved.emit()
	changed.emit()


func restore_own(pages_won: Variant, with_host: Variant) -> void:
	own_pages.clear()
	held = {}
	for page: Variant in pages_won if pages_won is Array else []:
		var usable := OwnPage.restored(page)
		if not usable.is_empty():
			own_pages.append(usable)
	taken = OwnPage.restored(with_host)


## What an item counts as after that many rooms. Only Fermented ones change, and they can become
## better than anything you can find.
static func ripe(item: String, after: int) -> String:
	if Data.trait_of(item) != "fermented":
		return item
	var rules: Dictionary = Data.traits.traits.fermented
	return Data.make_item(item.get_slice(":", 0), mini(1 + after / int(rules.rooms), int(rules.most)), "fermented")


static func _ripe(contents: Dictionary[String, String], after: int) -> Dictionary[String, String]:
	var now: Dictionary[String, String] = {}
	for slot in contents:
		now[slot] = ripe(contents[slot], after)
	return now


func _gifts() -> Dictionary:
	var gifts := {}
	for place: String in wild:
		var dish := Data.dish_of(place)
		var there: Dictionary = gifts.get_or_add(dish, {})
		there[wild[place]] = there.get(wild[place], 0) + int(Data.traits.traits.wild.level)
	return gifts


## Wild ingredients bring another flavor in every room. Returns the ingredients those are like.
## A Drink has no moment for a flavor.
func grow_wild(rng: RandomNumberGenerator) -> Array[String]:
	var places: Array[String] = []
	for slot in meal:
		if Data.trait_of(meal[slot]) == "wild" and Data.dish_of(slot) != "drink":
			places.append(slot)
	for i in extras.size():
		if Data.trait_of(extras[i]) == "wild":
			places.append("main_dish/extras/%d" % i)
	var like: Array[String] = []
	if places.is_empty():
		return like
	var before := wild.values()
	wild.clear()
	for place in places:
		var ids: Array[String] = []
		for id: String in Data.ingredients:
			var flavor := Data.flavor_of(id, Data.dish_of(place))
			if flavor != "" and flavor != "dash_shot" and id not in Data.rare() and flavor not in before:
				ids.append(id)
		like.append(ids[rng.randi() % ids.size()])
		wild[place] = Data.flavor_of(like.back(), Data.dish_of(place))
	new_reactions.clear()
	_work_out()
	new_mixes = _learn_mixes()
	improved.emit()
	return like


## A room was cleared. Returns the Fermented ingredients that got better by it.
func age() -> Array[String]:
	var better: Array[String] = []
	for item: String in meal.values() + extras:
		if ripe(item, rooms) != ripe(item, rooms + 1):
			better.append(item)
	rooms += 1
	if not better.is_empty():
		_work_out()
		improved.emit()
	return better


## The passives that change what cooking does: the Main Dish for both weapons, levels for every form
## and flavor, and forms that only work now and then but go further.
func bend(is_one_pot: bool, levels: int, is_slow: bool) -> void:
	if one_pot == is_one_pot and raw == levels and slow == is_slow:
		return
	one_pot = is_one_pot
	raw = levels
	slow = is_slow
	_work_out()
	improved.emit()
	changed.emit()


## The dish that a weapon really gets its effects from.
func _source(dish: String) -> String:
	return "main_dish" if one_pot and dish == "appetizer" else dish


## Every mix in the meal that wasn't known yet.
func _learn_mixes() -> Array[String]:
	var learned: Array[String] = []
	for dish: String in _active:
		for mix: String in _active[dish].mixes:
			if not known_mixes.has(mix):
				known_mixes[mix] = true
				learned.append(mix)
	return learned


## When a run ends.
func clear_meal() -> void:
	if not meal.is_empty():
		_remember_meal()
	meal = {}
	served.clear()
	extras.clear()
	sent_back.clear()
	_start_over()
	held = {}
	_active = {}
	_open_page()
	new_reactions.clear()
	new_mixes.clear()
	eaten.emit()
	changed.emit()


## Replaces everything with what a save holds, leaving out anything that no longer exists.
func restore(new_stock: Dictionary, new_meal: Dictionary, new_known: Array, new_reactions_known: Array, new_mixes_known: Array = [], new_pages: Array = []) -> void:
	stock.clear()
	slotted.clear()
	cooked.clear()
	served.clear()
	meal.clear()
	extras.clear()
	sent_back.clear()
	known.clear()
	known_reactions.clear()
	new_reactions.clear()
	known_mixes.clear()
	new_mixes.clear()
	pages.clear()
	for id: Variant in new_pages:
		if Data.twists.recipes.has(id):
			pages[id] = true
	for item: String in new_stock:
		if Data.is_item(item) and int(new_stock[item]) > 0:
			stock[item] = int(new_stock[item])
	for slot: String in new_meal:
		if Data.fits(new_meal[slot], slot):
			meal[slot] = new_meal[slot]
	for entry: String in new_known:
		known[entry] = true
	for reaction: String in new_reactions_known:
		if Data.reactions.has(reaction):
			known_reactions[reaction] = true
	for mix: String in new_mixes_known:
		if mix in Data.all_mixes():
			known_mixes[mix] = true
	_start_over()
	last_meal.clear()
	last_served.clear()
	_work_out()
	_learn_mixes()
	eaten.emit()
	changed.emit()


## That dish does nothing until it's served again. Its health stays, or getting the dish back would
## heal you.
func send_back(dish: String) -> void:
	if _active.has(dish) and dish not in sent_back:
		sent_back.append(dish)
		improved.emit()


func serve_again(dish: String) -> void:
	if dish in sent_back:
		sent_back.erase(dish)
		improved.emit()


## Dishes in the meal that do something now.
func served_dishes() -> Array[String]:
	var ids: Array[String] = []
	for dish: String in _active:
		if _works(dish) and _source(dish) == dish and dish not in _lent:
			ids.append(dish)
	return ids


func _works(dish: String) -> bool:
	return _active.has(dish) and dish not in sent_back and not (dish in _lent and own.dish in sent_back)


func bonus(stat: String) -> float:
	var sum := 0.0
	for dish: String in _active:
		if (stat != "max_health" and dish in sent_back) or _source(dish) != dish:
			continue
		sum += _active[dish].stats.get(stat, 0.0)
	return sum


## Effects the meal gives one dish's action.
func effects(dish: String) -> Array[String]:
	var granted: Array[String] = []
	dish = _source(dish)
	if _works(dish):
		granted.assign(_active[dish].grants)
	return granted


## How far a form or flavor in one dish goes, or 0 without it.
func twist(dish: String, id: String) -> float:
	dish = _source(dish)
	if not _works(dish):
		return 0.0
	var level := int(_active[dish].forms.get(id, 0))
	if level > 0 and slow and dish in ["main_dish", "appetizer"]:
		var rules: Dictionary = Data.passives.passives.slow_cooker
		return Data.twist_value(id, level + int(rules.levels), rules.limit)
	return Data.twist_value(id, level if level > 0 else int(_active[dish].flavors.get(id, 0)))


func flavors(dish: String) -> Array[String]:
	var ids: Array[String] = []
	dish = _source(dish)
	if _works(dish):
		ids.assign(_active[dish].flavors.keys())
	return ids


func has_mix(dish: String, mix: String) -> bool:
	dish = _source(dish)
	return _works(dish) and mix in _active[dish].mixes and not (mix in _granted and own.dish in sent_back)


## How long that dish's effects last, where 1 is normal.
func lasting(dish: String) -> float:
	dish = _source(dish)
	return _active[dish].lasting if _works(dish) else 1.0


## One line per dish of the eaten meal.
func meal_lines() -> Array[String]:
	var lines: Array[String] = []
	for dish: String in _active:
		lines.append("%s: %s" % [Data.dish_name(dish), Recipe.describe(dish, _active[dish], known_mixes)])
	return lines


## What the last meal or stew taught you, one line for each.
func news() -> Array[String]:
	var lines: Array[String] = []
	for mix in new_mixes:
		if Data.twists.recipes.has(mix):
			lines.append("New recipe: %s!" % Data.mix_text(mix))
	for id in new_reactions:
		lines.append("New reaction: %s! (%s)" % [Data.reactions[id].name, Data.reactions[id].text])
	var plain := new_mixes.filter(func(mix: String) -> bool: return not Data.twists.recipes.has(mix))
	if plain.size() == 1:
		lines.append("New mix: %s" % Data.mix_text(plain[0]))
	elif plain.size() > 1:
		lines.append("%d new mixes!" % plain.size())
	return lines


## One short line per dish of the eaten meal: what is in it, and the names of what that sets off.
func meal_names() -> Array[String]:
	var lines: Array[String] = []
	for dish: String in _active:
		if dish in sent_back:
			lines.append("%s: SENT BACK" % Data.dish_name(dish))
			continue
		if _source(dish) != dish:
			lines.append("%s: nothing, with One Pot" % Data.dish_name(dish))
			continue
		var names: Array[String] = []
		for slot in meal:
			var ingredient := _name_now(meal[slot], slot)
			if Data.dish_of(slot) == dish and ingredient not in names:
				names.append(ingredient)
		if dish == "main_dish":
			for i in extras.size():
				names.append("+%s" % _name_now(extras[i], "main_dish/extras/%d" % i))
		for mix: String in _active[dish].mixes:
			if Data.twists.recipes.has(mix):
				names.append(("%s!" if not _halved.has(mix) else "half of %s!") % Data.twists.recipes[mix].name)
		for reaction: String in _active[dish].reactions:
			names.append("%s!" % Data.reactions[reaction].name)
		if served.get(dish, 0) > 0:
			names.append("%s!" % Data.benches.results[served[dish]].name)
		if dish == own.get("dish", "") and held.is_empty():
			names.append("%s, your own page!" % own.name)
		if dish == kept:
			names.append("from your last meal")
		lines.append("%s: %s" % [Data.dish_name(dish), ", ".join(names)])
	return lines


## Without its quality, but with its trait, and what a Wild one brings in this room.
func _name_now(item: String, place: String) -> String:
	if Data.trait_of(item) == "":
		return Data.ingredient_of(item).name
	return Data.item_name(item) + (" (%s)" % Data.ingredients[Data.twist(wild[place]).ingredient].name if wild.has(place) else "")


## One line per dish of what is slotted, showing only what the player has discovered.
func preview_lines() -> Array[String]:
	var seen: Dictionary[String, String] = {}
	var hidden: Array[String] = []
	for slot in slotted:
		if known.has(_known_key(slotted[slot], slot)):
			seen[slot] = slotted[slot]
		elif Data.dish_of(slot) not in hidden:
			hidden.append(Data.dish_of(slot))
	var sums := Recipe.totals(_ripe(seen, 0), known_reactions.keys(), [] as Array[String], {}, raw, cooked)
	var lines: Array[String] = []
	for dish: Dictionary in Data.dishes:
		var parts: Array[String] = []
		if sums.has(dish.id):
			parts.append(Recipe.describe(dish.id, sums[dish.id], known_mixes))
		if dish.id in hidden:
			parts.append("???")
		if not parts.is_empty():
			lines.append("%s: %s" % [dish.name, ", ".join(parts)])
	return lines


## Everything in stock that fits a slot: by ingredient in data order, those with a trait first and then
## the best quality.
func choices(slot: String) -> Array[String]:
	var items: Array[String] = []
	if is_cooked(slot):
		return items
	for id: String in Data.ingredients:
		for item in _kinds(id):
			if count(item) > 0 and Data.fits(item, slot):
				items.append(item)
	return items


static func _kinds(id: String) -> Array[String]:
	var items: Array[String] = []
	for extra: String in Data.traits.traits:
		items.append(Data.make_item(id, 3, extra))
	for quality: int in [3, 2, 1]:
		items.append(Data.make_item(id, quality))
	return items


## Discovered reactions that putting this item in the slot would set off.
## Undiscovered items don't count, just like in the preview.
func new_reactions_with(item: String, slot: String) -> Array[String]:
	var found: Array[String] = []
	if not known.has(_known_key(item, slot)):
		return found
	var others: Array[String] = []
	for other in slotted:
		if other != slot and Data.dish_of(other) == Data.dish_of(slot) and known.has(_known_key(slotted[other], other)):
			others.append(slotted[other])
	var together := others.duplicate()
	together.append(item)
	for id: String in known_reactions:
		if Recipe.reacts(id, Data.dish_of(slot), together) and not Recipe.reacts(id, Data.dish_of(slot), others):
			found.append(id)
	return found


## Mixes that putting this item in the slot would make: what they do, and which are new to you.
## Recipes you have never made stay a secret.
func mix_hints(item: String, slot: String) -> Array[String]:
	var hints: Array[String] = []
	var dish := Data.dish_of(slot)
	if not known.has(_known_key(item, slot)):
		return hints
	var others: Dictionary[String, String] = {}
	for other in slotted:
		if other != slot and Data.dish_of(other) == dish and known.has(_known_key(slotted[other], other)):
			others[other] = slotted[other]
	var before := Recipe.totals(others, [])
	var had: Array = before[dish].mixes if before.has(dish) else []
	others[slot] = item
	for mix: String in Recipe.totals(others, [])[dish].mixes:
		if mix in had or (Data.twists.recipes.has(mix) and not known_mixes.has(mix)):
			continue
		var partner := ""
		for id in Data.mix_ingredients(mix):
			if id != item.get_slice(":", 0):
				partner = Data.ingredients[id].name
		hints.append(("" if known_mixes.has(mix) else "new with %s: " % partner) + Data.mix_text(mix))
	return hints


## Every way you know to make a mix: {"mix", "dish", "ingredients": [ids]}, recipes first.
func mix_combos() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for mix in Data.all_mixes():
		if not known_mixes.has(mix):
			continue
		var ids := Data.mix_ingredients(mix)
		for dish: String in Data.mix_dishes(mix):
			if ids.all(func(id: String) -> bool: return known.has(id + "/" + dish)):
				found.append({"mix": mix, "dish": dish, "ingredients": ids})
	return found


## Every way you know to set off a reaction: {"reaction", "dish", "ingredients": [ids]}.
## Only discovered reactions, and only ingredients you have eaten in that dish. Nothing superfluous.
func combos(only: String = "") -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for reaction: String in Data.reactions:
		if not known_reactions.has(reaction):
			continue
		for dish: Dictionary in Data.dishes:
			if only != "" and dish.id != only:
				continue
			var pool: Array = Data.ingredients.keys().filter(func(id: String) -> bool: return known.has("%s/%s" % [id, dish.id]))
			var working: Array[Array] = []
			for size: int in [2, 3]:
				for ids: Array in _groups(pool, size):
					if working.any(func(smaller: Array) -> bool: return _contains(ids, smaller)):
						continue
					if Recipe.reacts(reaction, dish.id, _plain_items(ids)) and not _best_fit(dish.id, ids).is_empty():
						working.append(ids)
			for ids: Array in working:
				found.append({"reaction": reaction, "dish": dish.id, "ingredients": ids})
	return found


## Everything you know how to make in one dish, with what it does as "texts". Ingredients that do
## several things together are one combo. What you can make now comes first, then what is in already.
func known_combos(dish: String) -> Array[Dictionary]:
	var learned := [known.size(), known_mixes.size(), known_reactions.size(), own_pages.size()]
	if learned != _combos_for:
		_combos_for = learned
		_combos.clear()
	if not _combos.has(dish):
		var by_items := {}
		for combo: Dictionary in mix_combos() + combos(dish):
			if combo.dish != dish:
				continue
			var ids: Array = combo.ingredients.duplicate()
			ids.sort()
			if combo.has("mix") and not Data.mix_trait(combo.mix).is_empty():
				ids.append(combo.mix)  # it needs more than its ingredients
			var one: Dictionary = by_items.get_or_add(ids, combo)
			one.merge(combo)
			one.get_or_add("texts", []).append(Data.mix_text(combo.mix) if combo.has("mix") else "%s: %s" % [Data.reactions[combo.reaction].name, Data.reactions[combo.reaction].text])
		_combos[dish] = by_items.values()
		for page in own_pages:
			if page.dish == dish:
				_combos[dish].push_front({"dish": dish, "ingredients": page.ingredients, "texts": ["%s, your own page. %s" % [page.name, OwnPage.text(page)]]})
	var ready: Array[Dictionary] = []
	var placed: Array[Dictionary] = []
	var lacking: Array[Dictionary] = []
	for combo: Dictionary in _combos[dish]:
		if is_placed(combo):
			placed.append(combo)
		elif missing_for(combo).is_empty():
			ready.append(combo)
		else:
			lacking.append(combo)
	return ready + placed + lacking


## Recipes that you haven't found the page of, and that you haven't cooked either. Those that need a
## trait are only in dungeons with the modifier that brings it.
func untold(mods: Array = []) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(Data.twists.recipes.keys().filter(func(id: String) -> bool:
		return not known_mixes.has(id) and not pages.has(id) and (Data.mix_trait(id).is_empty() or Data.mod_of(Data.mix_trait(id).id) in mods)))
	return ids


## Every recipe that the book has a page for by now.
func book() -> Array[String]:
	var ids: Array[String] = []
	for chapter in chapters():
		ids.append_array(chapter.recipes)
	return ids


func chapters() -> Array:
	return Data.story.chapters.filter(func(chapter: Dictionary) -> bool:
		return pressed or not chapter.get("pressed", false) or chapter.recipes.any(func(id: String) -> bool: return pages.has(id) or known_mixes.has(id)))


## What all your discoveries are worth for the web of passives.
func worth() -> int:
	var each: Dictionary = Data.passives.growth
	var recipes := recipes_cooked()
	return known.size() * int(each.known) + (known_mixes.size() - recipes) * int(each.mix) + known_reactions.size() * int(each.reaction) + recipes * int(each.recipe)


func recipes_cooked() -> int:
	return mended(Data.twists.recipes.keys())


## How many of these you have cooked, which mends their page.
func mended(ids: Array) -> int:
	return ids.filter(func(id: String) -> bool: return known_mixes.has(id)).size()


## Recipes for this dish that you've read about but never cooked.
func told_recipes(dish: String) -> Array[String]:
	var ids: Array[String] = []
	ids.assign(Data.twists.recipes.keys().filter(func(id: String) -> bool:
		return pages.has(id) and not known_mixes.has(id) and dish in Data.mix_dishes(id)))
	return ids


func read_page(id: String) -> void:
	pages[id] = true
	changed.emit()


## What the book says about a recipe. "is_known" once you have cooked it, and "is_told" if you found its page.
## Then "ingredients" has "" for the one you have to guess, and "text" is a riddle about it. "names" are
## those in words, with the trait one of them needs. An empty page says where it grows, if that's known.
func page(id: String) -> Dictionary:
	var recipe: Dictionary = Data.twists.recipes[id]
	var is_known := known_mixes.has(id)
	if not is_known and not pages.has(id):
		var needed := Data.mix_trait(id)
		return {"is_known": false, "is_told": false, "name": "???", "dishes": [], "ingredients": [], "names": [],
				"text": "" if needed.is_empty() else "Grows with a %s Spore" % Data.spores.mods[Data.mod_of(needed.id)].name}
	var ids := Data.mix_ingredients(id)
	if not is_known:
		ids[ids.find(recipe.riddle_for)] = ""
	return {"is_known": is_known, "is_told": true, "name": recipe.name, "dishes": Data.mix_dishes(id), "ingredients": ids, "names": Data.mix_names(id, "" if is_known else str(recipe.riddle_for)),
			"text": _sentence(recipe.text) if is_known else str(recipe.riddle)}


## A torn page, with the riddle on a line of its own.
func page_text(id: String) -> String:
	var about := page(id)
	var names: Array = about.names.filter(func(one: String) -> bool: return one != "?")
	return "%s, for your %s: %s, and one more.\n\"%s\"" % [about.name, " or ".join(about.dishes.map(Data.dish_name)), " and ".join(names), about.text]


## "form", "flavor" or "". This isn't a secret, unlike what it does.
func role(item: String, slot: String) -> String:
	var effect := Data.effect_in(item, Data.dish_of(slot))
	return "form" if effect.form != "" else "flavor" if effect.flavor != "" else ""


## Whether a flavor in this dish has a moment to happen at. A form has one, and so do dashing and walking.
func has_moment(dish: String) -> bool:
	return dish in ["dessert", "side"] or slotted.keys().any(func(slot: String) -> bool:
		return Data.dish_of(slot) == dish and Data.effect_in(slotted[slot], dish).form != "")


## What one dish of the slotted meal does, line by line, with ??? for what you haven't found out:
## {"kind", "ingredients": [ids], "text"}. A kind is form, flavor, asleep (a flavor without a form),
## combo or numbers.
func story(dish: String) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	var seen: Dictionary[String, String] = {}
	var forms: Dictionary[String, bool] = {}  # id -> whether you know it
	var flavors: Dictionary[String, bool] = {}
	for slot in Data.slots:
		if Data.dish_of(slot) != dish or not slotted.has(slot):
			continue
		var is_known := known.has(_known_key(slotted[slot], slot))
		if is_known:
			seen[slot] = slotted[slot]
		var effect := Data.effect_in(slotted[slot], dish)
		if effect.form != "":
			forms[effect.form] = is_known
		elif effect.flavor != "":
			flavors[effect.flavor] = is_known
		elif not is_known:
			lines.append({"kind": "numbers", "ingredients": [slotted[slot].get_slice(":", 0)], "text": "???  Eat it here to find out"})
	if _source(dish) != dish:
		return [{"kind": "numbers", "ingredients": [], "text": "Nothing, with One Pot. This weapon gets your Main Dish."}] as Array[Dictionary]
	if raw > 0 and dish == "drink":
		lines.append({"kind": "numbers", "ingredients": [], "text": "No potions, with Raw Food"})
	if slow and not forms.is_empty() and dish in ["main_dish", "appetizer"]:
		lines.append({"kind": "numbers", "ingredients": [], "text": "Slow Cooker: forms only work on every third attack, but go much further"})
	var sums := Recipe.totals(_ripe(seen, 0), known_reactions.keys(), [] as Array[String], {}, raw, cooked)
	var sum: Dictionary = sums.get(dish, {"stats": {}, "grants": [], "forms": {}, "flavors": {}, "mixes": [], "reactions": []})
	for form in forms:
		var maker: String = Data.twists.forms[form].ingredient
		lines.append({"kind": "form", "ingredients": [maker], "text": _sentence("%s %s" % [DOES[dish], Data.twist_text(form, sum.forms[form])]) if forms[form] else "???  Eat it here to find out"})
	for flavor in flavors:
		var id: String = Data.twists.flavors[flavor].ingredient
		if dish in ["dessert", "side"]:
			var moment: String = Data.twists.dash_moment if dish == "dessert" else Data.twists.step_moment
			lines.append({"kind": "flavor", "ingredients": [id], "text": _sentence("%s %s" % [moment, Data.twist_text(flavor, sum.flavors[flavor])]) if flavors[flavor] else "???  Eat it here to find out"})
		elif forms.is_empty():
			lines.append({"kind": "asleep", "ingredients": [id], "text": "Does something extra once there's a form"})
		for form in forms:
			if dish == "dessert" and not known_mixes.has(form + "/" + flavor):
				continue
			var text := "???  Eat it here to find out"
			if flavors[flavor] and forms[form]:
				text = _sentence("%s %s" % [Data.twists.forms[form].moment, Data.twist_text(flavor, sum.flavors[flavor])])
				if not known_mixes.has(form + "/" + flavor):
					text = "New! " + text
			lines.append({"kind": "flavor", "ingredients": [Data.twists.forms[form].ingredient, id], "text": text})
	for mix: String in sum.mixes:
		if Data.twists.recipes.has(mix) and known_mixes.has(mix):
			lines.append({"kind": "combo", "ingredients": Data.mix_ingredients(mix), "text": Data.mix_text(mix)})
	for reaction: String in sum.reactions:
		lines.append({"kind": "combo", "ingredients": [], "text": "%s: %s" % [Data.reactions[reaction].name, Data.reactions[reaction].text]})
	for page in own_pages:
		if page.dish == dish and _contains(_in_dish(dish), page.ingredients):
			lines.append({"kind": "combo", "ingredients": page.ingredients, "text": "%s: %s" % [page.name, OwnPage.text(page)]})
	if cooked.has(dish):
		lines.append({"kind": "cooked", "ingredients": [], "text": result_text(cooked[dish])})
	var numbers := Recipe.numbers(dish, sum)
	if numbers != "":
		lines.append({"kind": "numbers", "ingredients": [], "text": numbers})
	return lines


static func _sentence(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


## Whether this is what a recipe wants a trait on, with that trait.
static func _is_special(item: String, needed: Dictionary) -> bool:
	return Data.trait_of(item) == needed.id and needed.on in ["", item.get_slice(":", 0)]


## Ingredients there aren't enough of, counting what is already in that dish. Also "heirloom drumstick"
## and the like, or "leftover " if it can be on anything.
func missing_for(combo: Dictionary) -> Array[String]:
	var lacking: Array[String] = []
	var needed := Data.mix_trait(combo.get("mix", ""))
	if not needed.is_empty() and not (stock.keys() + _items_in(combo.dish)).any(_is_special.bind(needed)):
		lacking.append("%s %s" % [needed.id, needed.on])
	for id: String in combo.ingredients:
		if needed.get("on", "") == id:
			continue
		var have := _in_dish(combo.dish).count(id)
		for quality: int in [1, 2, 3]:
			have += count(Data.make_item(id, quality))
		if have < combo.ingredients.count(id) and id not in lacking:
			lacking.append(id)
	return lacking


func is_placed(combo: Dictionary) -> bool:
	var inside := _in_dish(combo.dish)
	var needed := Data.mix_trait(combo.get("mix", ""))
	return _contains(inside, combo.ingredients) and (needed.is_empty() or _items_in(combo.dish).any(_is_special.bind(needed))) and (not combo.has("reaction") or Recipe.reacts(combo.reaction, combo.dish, _plain_items(inside)))


## Puts a combination in its dish, best quality first. What is already there stays, unless it's in
## the way or would stop the reaction. Never uses one with a trait up, you have to pick those yourself.
## Except for what a recipe says by name.
func place_combo(combo: Dictionary) -> bool:
	if not missing_for(combo).is_empty() or cooked.has(combo.dish):
		return false
	var fit := _best_fit(combo.dish, combo.ingredients)
	var needed := Data.mix_trait(combo.get("mix", ""))
	var blockers: Array = Data.reactions[combo.reaction].get("blocked_by", []) if combo.has("reaction") else []
	for slot: String in slotted.keys():
		if Data.dish_of(slot) != combo.dish:
			continue
		var id := slotted[slot].get_slice(":", 0)
		var in_the_way: bool = fit[slot] != id if fit.has(slot) else (id in combo.ingredients
				or Data.tags_of(slotted[slot]).any(func(tag: String) -> bool: return tag in blockers))
		if fit.get(slot, "") == needed.get("on", "") and not needed.is_empty() and fit.has(slot):
			in_the_way = not _is_special(slotted[slot], needed)
		if in_the_way:
			_give_back(slotted[slot])
			slotted.erase(slot)
	for slot: String in fit:
		if slotted.has(slot):
			continue
		var items: Array[String] = []
		for quality: int in [3, 2, 1]:
			items.append(Data.make_item(fit[slot], quality))
		if needed.get("on", "") == fit[slot]:
			items = [Data.make_item(fit[slot], 3, needed.id)]
		for item in items:
			if count(item) > 0:
				_take(item)
				slotted[slot] = item
				break
	changed.emit()
	return true


## {slot: ingredient} that moves as little as possible, or empty if they don't all fit.
func _best_fit(dish: String, ids: Array) -> Dictionary:
	var best := {"cost": INF, "fit": {}}
	_try_fit(Data.slots.filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish), ids, 0, {}, 0, best)
	return best.fit


func _try_fit(open: Array, ids: Array, index: int, fit: Dictionary, cost: int, best: Dictionary) -> void:
	if cost >= best.cost:
		return
	if index == ids.size():
		best.cost = cost
		best.fit = fit.duplicate()
		return
	for slot: String in open:
		if not fit.has(slot) and Data.fits(Data.make_item(ids[index], 1), slot):
			var there: String = slotted.get(slot, "").get_slice(":", 0)
			fit[slot] = ids[index]
			_try_fit(open, ids, index + 1, fit, cost + (0 if there == ids[index] else 1 if there == "" else 3), best)
			fit.erase(slot)


func _items_in(dish: String) -> Array:
	return slotted.keys().filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish).map(func(slot: String) -> String: return slotted[slot])


func _in_dish(dish: String) -> Array:
	return slotted.keys().filter(func(slot: String) -> bool: return Data.dish_of(slot) == dish).map(
			func(slot: String) -> String: return slotted[slot].get_slice(":", 0))


static func _plain_items(ids: Array) -> Array[String]:
	var items: Array[String] = []
	for id: String in ids:
		items.append(Data.make_item(id, 1))
	return items


## Every group of that size in which the same one may come up twice, ignoring order.
static func _groups(pool: Array, size: int) -> Array[Array]:
	var groups: Array[Array] = []
	if size == 0:
		groups.append([])
		return groups
	for i in pool.size():
		for rest in _groups(pool.slice(i), size - 1):
			groups.append([pool[i]] + rest)
	return groups


static func _contains(all: Array, some: Array) -> bool:
	return some.all(func(id: String) -> bool: return all.count(id) >= some.count(id))


func slot_hint(slot: String) -> String:
	return hint(slotted[slot], slot)


## What an item does or would do in a slot, or ??? until it has been eaten in that dish.
func hint(item: String, slot: String) -> String:
	if not known.has(_known_key(item, slot)):
		return "???"
	var dish := Data.dish_of(slot)
	var effect := Data.effect_in(item, dish)
	# A flavor counts as long as its dish has a moment for it.
	if not (has_moment(dish) and effect.flavor != "") and effect.stats.is_empty() and effect.amplify == 0.0 and not effect.grants.is_empty():
		var already: Array = []
		for other in Data.slots:
			if other == slot:
				if slotted.get(slot, "") == item:
					break  # of two that do the same, the first one counts
				continue
			if slotted.has(other) and Data.dish_of(other) == dish:
				already.append_array(Data.effect_in(slotted[other], dish).grants)
		if effect.grants.all(func(grant: String) -> bool: return grant in already):
			return "Adds nothing"
	return Recipe.describe_item(ripe(item, 0), dish)


func _known_key(item: String, slot: String) -> String:
	return "%s/%s" % [item.get_slice(":", 0), Data.dish_of(slot)]


func _take(item: String) -> void:
	stock[item] -= 1
	if stock[item] == 0:
		stock.erase(item)


func _give_back(item: String) -> void:
	stock[item] = count(item) + 1
