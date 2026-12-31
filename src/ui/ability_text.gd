## What an ability does, in words: for the match's tooltips and, in short,
## for the art studio. A new kind of ability needs a line here.
extends RefCounted

const Words := preload("res://src/text/words.gd")


static func tiles(cat: RefCounted, units: int) -> String:
	var t: float = float(units) / cat.units_per_tile
	return Words.t("1 tile") if t == 1.0 else Words.t("%s tiles", str(snappedf(t, 0.1)).trim_suffix(".0"))


static func secs(cat: RefCounted, ticks: int) -> String:
	return Words.t("%ss", "%.1f" % (float(ticks) / cat.tps))


## Numbers that grow with a hero: "20/30/40".
static func levels(v) -> String:
	if typeof(v) == TYPE_ARRAY:
		return "/".join(v.map(func(x): return str(int(x))))
	return str(int(v))


static func level_secs(cat: RefCounted, v) -> String:
	if typeof(v) == TYPE_ARRAY:
		return Words.t("%ss", "/".join(v.map(func(x): return "%.1f" % (float(x) / cat.tps))))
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
		"chain":
			return Words.t("Autocast with %d+ enemies within %s: lightning hits one for %s damage, then jumps to %d more within %s of each other, losing %d%% per jump.", [few, reach, value, int(ab["jumps"]), tiles(cat, int(ab["jump_units"])), int(ab.get("falloff_pct", 0))])
		"fork":
			return Words.t("Autocast with %d+ enemies within %s: lightning hits one for %s damage and forks to %d more within %s of it, for %d%% less.", [few, reach, value, most - 1, radius, int(ab.get("falloff_pct", 0))])
		"tempest":
			return Words.t("Autocast: a thunderstorm hangs over a group of %d+ enemies up to %s away for %s. Every %s a bolt strikes somebody within %s, for %s damage to up to %d enemies. It ends if the hero falls.", [
				few, reach, secs(cat, int(ab["tempest_ticks"])), secs(cat, int(ab["every_ticks"])), radius, value, most])
		"burst", "storm":
			return Words.t("Autocast: hits %d-%d enemies within %s of a target up to %s away for %s %s damage", [few, most, radius, reach, value, Words.t(str(ab["attack"]))]) \
				+ (Words.t(", slowing them %s%% for %s", [levels(ab["slow_pct"]), secs(cat, int(ab["slow_ticks"]))]) if ab.has("slow_pct") else "") + Words.t(".") \
				+ (Words.t(" Below half health she attacks %s%% faster.", levels(ab["overdrive_pct"])) if ab.has("overdrive_pct") else "")
		"stun":
			return Words.t("Autocast: stuns %s (heroes first, then siege) for %s. The target can't be stunned again for %s.", [
				Words.t("a nearby enemy") if most == 1 else Words.t("up to %d nearby enemies", most), times, secs(cat, int(ab["immune_ticks"]))])
		"drain":
			return Words.t("Autocast: drains up to %s mana from the enemy hero with the most mana within %s, dealing %d damage per point drained.", [value, reach, int(ab["damage_per_mana"])])
		"rally":
			return Words.t("Aura: allies within %s deal %s%% more damage.\nAutocast with %d+ allies near and an enemy close: allies attack %s%% faster for %s.", [tiles(cat, int(ab["aura_units"])), value,
				int(ab["min_allies"]), levels(ab["haste_pct"]), secs(cat, int(ab["haste_ticks"]))])
		"heal":
			return Words.t("Autocast with %d+ friends badly hurt within %s: heals up to %d of them for %s health.", [few, radius, most, value])
		"taunt":
			return Words.t("Autocast with %d+ enemies within %s: they must attack this hero for %s, who takes %s%% less damage meanwhile.", [few, reach, secs(cat, int(ab["taunt_ticks"])), value])
		"barrier":
			return Words.t("Autocast with %d+ allies near and an enemy close: shields up to %d allies within %s from the next %s damage, for %s.", [int(ab["min_allies"]), most, radius, value, secs(cat, int(ab["ward_ticks"]))])
		"guard":
			return Words.t("Autocast with %d+ allies near and an enemy close: allies within %s take %s%% less damage for %s.", [int(ab["min_allies"]), radius, value, secs(cat, int(ab["guard_ticks"]))])
		"execute":
			return Words.t("Autocast: deals %s damage to the strongest enemy within %s that is below %d%% health. Gives back %d mana if it falls.", [value, reach, int(ab["below_pct"]), int(ab["refund"])])
		"summon":
			return Words.t("Autocast with an enemy within %s: calls %s of the family's own troops to its side for %s.", [tiles(cat, int(ab["enemy_units"])), levels(ab["count"]), times])
		"smash":
			return Words.t("Autocast: hits a tower within %s for %dx %s damage. With no tower near, the healthiest enemy takes %s damage.", [reach, int(ab["structure_multiplier"]), value, value])
		"plague":
			return Words.t("Autocast: poisons %d-%d enemies within %s of a target up to %s away. They lose %s health a second for %s, straight through armor.", [few, most, radius, reach, value, secs(cat, int(ab["poison_ticks"]))])
		"fear":
			return Words.t("Autocast: %d-%d enemies within %s run for home for %s.", [few, most, reach, times])
		"line":
			return Words.t("Autocast: hits %d-%d enemies in a line %s long for %s %s damage.", [few, most, reach, value, Words.t(str(ab.get("attack", "heroic")))])
		"siphon":
			return Words.t("Autocast: takes %s health from each of %d-%d enemies within %s and heals this hero by %d%% of it.", [value, few, most, reach, int(ab["heal_pct"])])
		"snare":
			return Words.t("Autocast: %d-%d enemies within %s of a target up to %s away can't walk for %s and take %s damage. They can still attack.", [few, most, radius, reach, times, levels(ab["damage"])])
		"mark":
			return Words.t("Autocast: marks %d-%d enemies within %s of a target up to %s away. They take %s%% more damage for %s.", [few, most, radius, reach, value, secs(cat, int(ab["mark_ticks"]))])
		"weaken":
			return Words.t("Autocast: %d-%d enemies within %s deal %s%% less damage for %s.", [few, most, reach, value, secs(cat, int(ab["weak_ticks"]))])
		"volley":
			return Words.t("Autocast: hits %d-%d enemies within %s at once for %s %s damage each.", [few, most, reach, value, Words.t(str(ab.get("attack", "heroic")))])
	return ""


## A troop's ability. `amount` is its main number (catalog.spell_amount).
static func troop(cat: RefCounted, ab: Dictionary, amount: int) -> String:
	var every := secs(cat, int(ab.get("cooldown_ticks", 0)))
	var reach := tiles(cat, int(ab.get("reach_units", 0)))
	var radius := tiles(cat, int(ab.get("radius_units", 0)))
	var lasts := secs(cat, int(ab.get("duration_ticks", 0)))
	match str(ab["kind"]):
		"chain":
			return Words.t("Autocast every %s: a bolt hits an enemy up to %s away for %d %s damage, then jumps to %d more enemies within %s of each other, losing %d%% per jump.", [
				every, reach, amount, Words.t(str(ab["attack"])), int(ab["jumps"]), tiles(cat, int(ab["jump_units"])), int(ab.get("falloff_pct", 0))])
		"fork":
			return Words.t("Autocast every %s: lightning hits an enemy up to %s away for %d damage and forks to %d more within %s of it, for %d%% less.", [
				every, reach, amount, int(ab["max_targets"]) - 1, radius, int(ab.get("falloff_pct", 0))])
		"breath":
			return Words.t("Autocast every %s: hits up to %d enemies in a line %s long for %d damage each.", [every, int(ab["max_targets"]), reach, amount])
		"berserk":
			return Words.t("Autocast every %s with an enemy within %s: it and up to %d nearby allies attack %d%% faster for %s.", [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]) - 1, amount, lasts])
		"aura":
			var does: String = {
				"armor": Words.t("allies within %s take %d less damage from each hit"),
				"haste": Words.t("allies within %s attack %d%% faster"),
				"lifesteal": Words.t("allies within %s heal %d%% of the damage they deal to troops"),
				"mend": Words.t("allies within %s mend %d health every second"),
				"thorns": Words.t("enemies who strike an ally within %s up close take %d%% of the damage back"),
				"swift": Words.t("allies within %s walk %d%% faster"),
				"might": Words.t("allies within %s deal %d%% more damage"),
				"dodge": Words.t("allies within %s dodge %d%% of the shots at them"),
				"phase": Words.t("allies within %s dodge %d%% of all attacks, up close too"),
				"wreck": Words.t("allies within %s deal %d%% more damage to towers, paintings and the Masterpiece"),
				"dread": Words.t("enemies within %s deal %d%% less damage"),
				"luck": Words.t("attacks of allies within %s have a %d%% chance to hit twice as hard"),
				"mirror": Words.t("enemies who shoot an ally within %s take %d%% of the damage back"),
				"drowsy": Words.t("enemies within %s attack %d%% slower"),
				"frenzy": Words.t("badly hurt allies within %s deal %d%% more damage"),
				"cull": Words.t("allies within %s deal %d%% more damage to badly hurt enemies"),
				"aim": Words.t("attacks of allies within %s never miss, whoever dodges, and deal %d%% more damage"),
				"breach": Words.t("hits of allies within %s ignore all protection from the target's friends and %d%% of its own armor, and hit protected troops that much harder"),
				"cover": Words.t("allies within %s take %d%% less damage from shots, towers' shots too"),
				"parry": Words.t("allies within %s take %d%% less damage from attacks up close"),
				"flak": Words.t("allies within %s deal %d%% more damage to flyers, and a fifth of that to everyone else"),
				"smite_undead": Words.t("allies within %s deal %d%% more damage to undead families and mend %d health every second"),
			}[str(ab["stat"])]
			return Words.t("Aura: %s. The strongest aura of a kind applies; they don't stack.", Words.fill(does, [radius, amount] + ([maxi(int(ab["mend"]) * amount / int(ab["amount"]), 1)] if ab.has("mend") else [])))
		"chill":
			return Words.t("Its hits slow the target's walking and attacks by %d%% for %s.", [amount, lasts])
		"burst":
			return Words.t("Pops when it falls: up to %d enemies within %s take %d %s damage.", [int(ab["max_targets"]), radius, amount, Words.t(str(ab["attack"]))])
		"poison":
			return Words.t("Its hits poison: the target loses %d health a second for %s, straight through armor.", [amount, lasts])
		"mark":
			return Words.t("Its hits mark the target, which takes %d%% more damage from everyone for %s.", [amount, lasts])
		"sunder":
			return Words.t("Its hits eat armor: the target blocks %d less damage from each hit for %s.", [amount, lasts])
		"ward":
			return Words.t("Autocast every %s with an enemy within %s: shields up to %d allies within %s from the next %d damage, for %s.", [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]), radius, amount, lasts])
		"rescue":
			return Words.t("Autocast every %s: heals the %d most hurt allies within %s by %d health at once.", [every, int(ab["max_allies"]), radius, amount])
		"snare":
			return Words.t("Autocast every %s: up to %d enemies within %s can't walk for %s. They can still attack.", [every, int(ab["max_targets"]), reach, secs(cat, amount)])
		"fear":
			return Words.t("Autocast every %s: up to %d enemies within %s run for home for %s.", [every, int(ab["max_targets"]), reach, secs(cat, amount)])
		"daze":
			return Words.t("Autocast every %s: up to %d enemies within %s can neither walk nor attack for %s.", [every, int(ab["max_targets"]), reach, secs(cat, amount)])
		"volley":
			return Words.t("Autocast every %s: shoots up to %d enemies within %s at once for %d %s damage each.", [every, int(ab["max_targets"]), reach, amount, Words.t(str(ab["attack"]))])
		"farewell":
			return Words.t("When it falls, up to %d allies within %s are healed by %d health.", [int(ab["max_targets"]), radius, amount])
		"guardian":
			return Words.t("Every %s it saves an ally within %s from falling, who stands up again with %d%% health.", [every, radius, amount])
		"raise":
			return Words.t("Every %s, when an ally within %s falls, one of the family's own troops rises in its place with %d%% health, for %s.", [every, radius, int(ab["hp_pct"]), secs(cat, amount)])
		"bounty":
			return Words.t("Pays you %d coins for every enemy that falls within %s.", [amount, radius])
		"infect":
			return Words.t("Its hits infect: a target that falls within %s gets up on your side as one of the family's own troops with %d%% health, for %s.", [lasts, int(ab["hp_pct"]), secs(cat, amount)])
		"fuse":
			return Words.t("Its hits light a fuse. After %s, or when the target falls, it goes off: the target and its friends within %s, %d at most, take %d %s damage.", [
				lasts, radius, int(ab["max_targets"]), amount, Words.t(str(ab["attack"]))])
		"blind":
			return Words.t("Its hits blind: the target's attacks miss %d%% of the time for %s.", [amount, lasts])
		"hex":
			return Words.t("Autocast every %s: hexes up to %d enemies within %s, whose attacks miss %d%% of the time for %s. This adds to their target's own chance to dodge.", [
				every, int(ab["max_targets"]), reach, amount, lasts])
		"sap":
			return Words.t("Its hits tire: the target deals %d%% less damage for %s.", [amount, lasts])
		"juice":
			return Words.t("Its hits squeeze: whoever attacks the target heals by %d%% of the damage, for %s.", [amount, lasts])
		"transfuse":
			return Words.t("Autocast every %s: takes health from up to %d enemies within %s, %d %s damage each, and shares it among the %d most hurt allies within %s.", [
				every, int(ab["max_targets"]), reach, amount, Words.t(str(ab["attack"])), int(ab["max_allies"]), radius])
		"charge":
			return Words.t("Autocast every %s with an enemy within %s: the next attack of up to %d allies within %s deals %d%% more damage.", [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]), radius, amount])
		"brace":
			return Words.t("Autocast every %s with an enemy within %s: up to %d allies within %s take %d%% less damage for %s.", [
				every, tiles(cat, int(ab["trigger_units"])), int(ab["max_allies"]), radius, amount, lasts])
		"shrink":
			return Words.t("Autocast every %s: shrinks the %d healthiest enemies within %s, who deal %d%% less and take %d%% more damage for %s.", [
				every, int(ab["max_targets"]), reach, amount, amount, lasts])
		"cure":
			return Words.t("Autocast every %s: heals the %d allies within %s who need it most by %d health and frees them from everything bad an enemy put on them.", [every, int(ab["max_allies"]), radius, amount])
		"stomp":
			return Words.t("Autocast every %s: up to %d enemies within %s take %d %s damage and are %d%% slower for %s.", [
				every, int(ab["max_targets"]), reach, amount, Words.t(str(ab["attack"])), int(ab["slow_pct"]), lasts])
		"call":
			return Words.t("Autocast every %s with an enemy within %s: calls one of the family's own troops to its side for %s.", [every, tiles(cat, int(ab["trigger_units"])), secs(cat, amount)])
		"snipe":
			return Words.t("Autocast every %s: hits the healthiest enemy within %s for %d %s damage.", [every, reach, amount, Words.t(str(ab["attack"]))])
		"grudge":
			return Words.t("When it falls, up to %d allies within %s attack %d%% faster for %s.", [int(ab["max_allies"]), radius, amount, lasts])
		"feast":
			return Words.t("Whenever an enemy falls within %s, the %d most hurt allies around are healed by %d health.", [radius, int(ab["max_allies"]), amount])
	return ""


## The main numbers of a hero's ability as the hero levels up, for the studio.
static func hero_short(cat: RefCounted, ab: Dictionary) -> String:
	var kind := str(ab["kind"])
	var v: Array = ab[cat.HERO_SPELL_KEYS[kind][-1]]
	if str(cat.HERO_SPELL_KEYS[kind][-1]).ends_with("_ticks"):
		v = v.map(func(n): return snappedf(float(n) / cat.tps, 0.1))
	var text: String = {"stun": Words.t("%ss stun"), "drain": Words.t("%s mana"), "rally": Words.t("%s%% faster"), "heal": Words.t("heals %s"), "taunt": Words.t("blocks %s%%"), "barrier": Words.t("blocks %s"),
		"guard": Words.t("blocks %s%%"), "summon": Words.t("for %ss"), "plague": Words.t("%s damage a second"), "fear": Words.t("for %ss"), "snare": Words.t("for %ss"), "mark": Words.t("%s%% more damage"),
		"weaken": Words.t("%s%% weaker")}.get(kind, Words.t("%s damage"))
	return Words.fill(text, "/".join(v.map(func(n): return str(n))))


## The same of a troop's, from the painting's first creature to its last.
static func troop_short(cat: RefCounted, ab: Dictionary, first: int, last: int) -> String:
	var n := "%d-%d" % [first, last]
	if cat.SPELL_KEYS[ab["kind"]].ends_with("_ticks"):
		n = "%s-%s" % [snappedf(float(first) / cat.tps, 0.1), snappedf(float(last) / cat.tps, 0.1)]
	var text: String = {"mend": Words.t("heals %s/s"), "armor": Words.t("blocks %s"), "lifesteal": Words.t("%s%% of hits"), "chill": Words.t("%s%% slower"), "haste": Words.t("%s%% faster"), "berserk": Words.t("%s%% faster"),
		"thorns": Words.t("%s%% back"), "swift": Words.t("%s%% faster"), "might": Words.t("%s%% more damage"), "dodge": Words.t("dodges %s%%"), "phase": Words.t("dodges %s%%"), "wreck": Words.t("%s%% more damage"), "dread": Words.t("%s%% weaker"),
		"poison": Words.t("%s damage a second"), "mark": Words.t("%s%% more damage"), "sunder": Words.t("%s armor"), "ward": Words.t("blocks %s"), "rescue": Words.t("heals %s"), "farewell": Words.t("heals %s"),
		"guardian": Words.t("with %s%% health"), "snare": Words.t("for %ss"), "fear": Words.t("for %ss"), "daze": Words.t("for %ss"), "raise": Words.t("for %ss"), "bounty": Words.t("%s coins each"),
		"luck": Words.t("%s%% chance"), "mirror": Words.t("%s%% back"), "drowsy": Words.t("%s%% slower"), "frenzy": Words.t("%s%% more damage"), "cull": Words.t("%s%% more damage"),
		"aim": Words.t("%s%% more damage"), "breach": Words.t("ignores %s%%"), "cover": Words.t("blocks %s%%"), "parry": Words.t("blocks %s%%"), "flak": Words.t("%s%% more damage"), "smite_undead": Words.t("%s%% more damage"),
		"infect": Words.t("for %ss"), "blind": Words.t("%s%% misses"), "hex": Words.t("%s%% misses"), "sap": Words.t("%s%% weaker"), "juice": Words.t("%s%% of hits"), "charge": Words.t("%s%% more damage"), "brace": Words.t("blocks %s%%"),
		"shrink": Words.t("%s%% weaker"), "cure": Words.t("heals %s"), "call": Words.t("for %ss"), "grudge": Words.t("%s%% faster"), "feast": Words.t("heals %s")}.get(str(ab.get("stat", ab["kind"])), Words.t("%s damage"))
	return Words.fill(text, n)
