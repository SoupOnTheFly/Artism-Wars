## What an ability does, in words: for the match's tooltips and, in short,
## for the art studio. A new kind of ability needs a line here.
extends RefCounted


static func tiles(cat: RefCounted, units: int) -> String:
	var t: float = float(units) / cat.units_per_tile
	return "%s tile%s" % [str(snappedf(t, 0.1)).trim_suffix(".0"), "" if t == 1.0 else "s"]


static func secs(cat: RefCounted, ticks: int) -> String:
	return "%.1fs" % (float(ticks) / cat.tps)


## Numbers that grow with a hero: "20/30/40".
static func levels(v) -> String:
	if typeof(v) == TYPE_ARRAY:
		return "/".join(v.map(func(x): return str(int(x))))
	return str(int(v))


static func level_secs(cat: RefCounted, v) -> String:
	if typeof(v) == TYPE_ARRAY:
		return "/".join(v.map(func(x): return secs(cat, int(x)))).replace("s/", "/")
	return secs(cat, int(v))


## A hero's ability, without its mana and cooldown.
static func hero(cat: RefCounted, ab: Dictionary) -> String:
	var kind := str(ab["kind"])
	var reach := tiles(cat, int(ab.get("reach_units", 0)))
	var radius := tiles(cat, int(ab.get("radius_units", 0)))
	var few := int(ab.get("min_targets", 1))
	var most := int(ab.get("max_targets", 1))
	var value := levels(ab[cat.HERO_SPELL_KEYS[kind][0]])
	var times := level_secs(cat, ab[cat.HERO_SPELL_KEYS[kind][0]])
	match kind:
		"burst", "storm":
			return "Autocast: hits %d-%d enemies within %s of a target up to %s away for %s %s damage" % [few, most, radius, reach, value, str(ab["attack"])] \
				+ (", slowing them %s%% for %s" % [levels(ab["slow_pct"]), secs(cat, int(ab["slow_ticks"]))] if ab.has("slow_pct") else "") + "." \
				+ (" Below half health she attacks %s%% faster." % levels(ab["overdrive_pct"]) if ab.has("overdrive_pct") else "")
		"stun":
			return "Autocast: stuns %s (heroes first, then siege) for %s. The target can't be stunned again for %s." % [
				"a nearby enemy" if most == 1 else "up to %d nearby enemies" % most, times, secs(cat, int(ab["immune_ticks"]))]
		"drain":
			return "Autocast: drains up to %s mana from the enemy hero with the most mana within %s, dealing %d damage per point drained." % [value, reach, int(ab["damage_per_mana"])]
		"rally":
			return "Aura: allies within %s deal %s%% more damage.\nAutocast with %d+ allies near and an enemy close: allies attack %s%% faster for %s." % [tiles(cat, int(ab["aura_units"])), value,
				int(ab["min_allies"]), levels(ab["haste_pct"]), secs(cat, int(ab["haste_ticks"]))]
		"heal":
			return "Autocast with %d+ friends badly hurt within %s: heals up to %d of them for %s health." % [few, radius, most, value]
		"taunt":
			return "Autocast with %d+ enemies within %s: they must attack this hero for %s, who takes %s%% less damage meanwhile." % [few, reach, secs(cat, int(ab["taunt_ticks"])), value]
		"barrier":
			return "Autocast with %d+ allies near and an enemy close: shields up to %d allies within %s from the next %s damage, for %s." % [int(ab["min_allies"]), most, radius, value, secs(cat, int(ab["ward_ticks"]))]
		"guard":
			return "Autocast with %d+ allies near and an enemy close: allies within %s take %s%% less damage for %s." % [int(ab["min_allies"]), radius, value, secs(cat, int(ab["guard_ticks"]))]
		"execute":
			return "Autocast: deals %s damage to the strongest enemy within %s that is below %d%% health. Gives back %d mana if it falls." % [value, reach, int(ab["below_pct"]), int(ab["refund"])]
		"summon":
			return "Autocast with an enemy within %s: calls %s of the family's own troops to its side for %s." % [tiles(cat, int(ab["enemy_units"])), levels(ab["count"]), times]
		"smash":
			return "Autocast: hits a tower within %s for %dx %s damage. With no tower near, the healthiest enemy takes %s damage." % [reach, int(ab["structure_multiplier"]), value, value]
		"plague":
			return "Autocast: poisons %d-%d enemies within %s of a target up to %s away. They lose %s health a second for %s, straight through armor." % [few, most, radius, reach, value, secs(cat, int(ab["poison_ticks"]))]
		"fear":
			return "Autocast: %d-%d enemies within %s run for home for %s." % [few, most, reach, times]
		"line":
			return "Autocast: hits %d-%d enemies in a line %s long for %s %s damage." % [few, most, reach, value, str(ab.get("attack", "heroic"))]
		"siphon":
			return "Autocast: takes %s health from each of %d-%d enemies within %s and heals this hero by %d%% of it." % [value, few, most, reach, int(ab["heal_pct"])]
		"snare":
			return "Autocast: %d-%d enemies within %s of a target up to %s away can't walk for %s and take %s damage. They can still attack." % [few, most, radius, reach, times, levels(ab["damage"])]
		"mark":
			return "Autocast: marks %d-%d enemies within %s of a target up to %s away. They take %s%% more damage for %s." % [few, most, radius, reach, value, secs(cat, int(ab["mark_ticks"]))]
		"weaken":
			return "Autocast: %d-%d enemies within %s deal %s%% less damage for %s." % [few, most, reach, value, secs(cat, int(ab["weak_ticks"]))]
		"volley":
			return "Autocast: hits %d-%d enemies within %s at once for %s %s damage each." % [few, most, reach, value, str(ab.get("attack", "heroic"))]
	return ""


## A troop's ability. `amount` is its main number (catalog.spell_amount).
static func troop(cat: RefCounted, ab: Dictionary, amount: int) -> String:
	var every := secs(cat, int(ab.get("cooldown_ticks", 0)))
	var reach := tiles(cat, int(ab.get("reach_units", 0)))
	var radius := tiles(cat, int(ab.get("radius_units", 0)))
	var lasts := secs(cat, int(ab.get("duration_ticks", 0)))
	match str(ab["kind"]):
		"chain":
			return "Autocast every %s: a bolt hits an enemy up to %s away for %d %s damage, then jumps to %d more enemies within %s of each other, losing %d%% per jump." % [
				every, reach, amount, str(ab["attack"]), int(ab["jumps"]), tiles(cat, int(ab["jump_units"])), int(ab.get("falloff_pct", 0))]
		"berserk":
			return "Autocast every %s with an enemy within %s: it and up to %d nearby allies attack %d%% faster for %s." % [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]) - 1, amount, lasts]
		"aura":
			var does: String = {
				"armor": "allies within %s take %d less damage from each hit",
				"haste": "allies within %s attack %d%% faster",
				"lifesteal": "allies within %s heal %d%% of the damage they deal to troops",
				"mend": "allies within %s mend %d health every second",
				"thorns": "enemies who strike an ally within %s up close take %d%% of the damage back",
				"swift": "allies within %s walk %d%% faster",
				"might": "allies within %s deal %d%% more damage",
				"dodge": "allies within %s dodge %d%% of the attacks on them",
				"wreck": "allies within %s deal %d%% more damage to towers, paintings and the Masterpiece",
				"dread": "enemies within %s deal %d%% less damage",
			}[str(ab["stat"])]
			return "Aura: %s. The strongest aura of a kind applies; they don't stack." % (does % [radius, amount])
		"chill":
			return "Its hits slow the target's walking and attacks by %d%% for %s." % [amount, lasts]
		"burst":
			return "Pops when it falls: up to %d enemies within %s take %d %s damage." % [int(ab["max_targets"]), radius, amount, str(ab["attack"])]
		"poison":
			return "Its hits poison: the target loses %d health a second for %s, straight through armor." % [amount, lasts]
		"mark":
			return "Its hits mark the target, which takes %d%% more damage from everyone for %s." % [amount, lasts]
		"sunder":
			return "Its hits eat armor: the target blocks %d less damage from each hit for %s." % [amount, lasts]
		"ward":
			return "Autocast every %s with an enemy within %s: shields up to %d allies within %s from the next %d damage, for %s." % [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]), radius, amount, lasts]
		"rescue":
			return "Autocast every %s: heals the %d most hurt allies within %s by %d health at once." % [every, int(ab["max_allies"]), radius, amount]
		"snare":
			return "Autocast every %s: up to %d enemies within %s can't walk for %s. They can still attack." % [every, int(ab["max_targets"]), reach, secs(cat, amount)]
		"fear":
			return "Autocast every %s: up to %d enemies within %s run for home for %s." % [every, int(ab["max_targets"]), reach, secs(cat, amount)]
		"daze":
			return "Autocast every %s: up to %d enemies within %s can neither walk nor attack for %s." % [every, int(ab["max_targets"]), reach, secs(cat, amount)]
		"volley":
			return "Autocast every %s: shoots up to %d enemies within %s at once for %d %s damage each." % [every, int(ab["max_targets"]), reach, amount, str(ab["attack"])]
		"farewell":
			return "When it falls, up to %d allies within %s are healed by %d health." % [int(ab["max_targets"]), radius, amount]
		"guardian":
			return "Every %s it saves an ally within %s from falling, who stands up again with %d%% health." % [every, radius, amount]
		"raise":
			return "Every %s, when an ally within %s falls, one of the family's own troops rises in its place with %d%% health, for %s." % [every, radius, int(ab["hp_pct"]), secs(cat, amount)]
		"bounty":
			return "Pays you %d coins for every enemy that falls within %s." % [amount, radius]
	return ""


## The main numbers of a hero's ability as the hero levels up, for the studio.
static func hero_short(cat: RefCounted, ab: Dictionary) -> String:
	var kind := str(ab["kind"])
	var v: Array = ab[cat.HERO_SPELL_KEYS[kind][-1]]
	if str(cat.HERO_SPELL_KEYS[kind][-1]).ends_with("_ticks"):
		v = v.map(func(n): return snappedf(float(n) / cat.tps, 0.1))
	var text: String = {"stun": "%ss stun", "drain": "%s mana", "rally": "%s%% faster", "heal": "heals %s", "taunt": "blocks %s%%", "barrier": "blocks %s",
		"guard": "blocks %s%%", "summon": "for %ss", "plague": "%s damage a second", "fear": "for %ss", "snare": "for %ss", "mark": "%s%% more damage",
		"weaken": "%s%% weaker"}.get(kind, "%s damage")
	return text % "/".join(v.map(func(n): return str(n)))


## The same of a troop's, from the painting's first creature to its last.
static func troop_short(cat: RefCounted, ab: Dictionary, first: int, last: int) -> String:
	var n := "%d-%d" % [first, last]
	if cat.SPELL_KEYS[ab["kind"]].ends_with("_ticks"):
		n = "%s-%s" % [snappedf(float(first) / cat.tps, 0.1), snappedf(float(last) / cat.tps, 0.1)]
	var text: String = {"mend": "heals %s/s", "armor": "blocks %s", "lifesteal": "%s%% of hits", "chill": "%s%% slower", "haste": "%s%% faster", "berserk": "%s%% faster",
		"thorns": "%s%% back", "swift": "%s%% faster", "might": "%s%% more damage", "dodge": "dodges %s%%", "wreck": "%s%% more damage", "dread": "%s%% weaker",
		"poison": "%s damage a second", "mark": "%s%% more damage", "sunder": "%s armor", "ward": "blocks %s", "rescue": "heals %s", "farewell": "heals %s",
		"guardian": "with %s%% health", "snare": "for %ss", "fear": "for %ss", "daze": "for %ss", "raise": "for %ss", "bounty": "%s coins each"}.get(str(ab.get("stat", ab["kind"])), "%s damage")
	return text % n
