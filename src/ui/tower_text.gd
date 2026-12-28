## What a family's tower does besides its plain shots, in words. A new key in
## catalog.gd TOWER_KEYS, TOWER_EFFECTS or TOWER_AIDS needs a line here.
extends RefCounted

const Words := preload("res://src/text/words.gd")
const AbilityText := preload("res://src/ui/ability_text.gd")


## Whole sentences for one tier of the built tower, or "" for a plain one.
static func style(cat: RefCounted, tier: Dictionary) -> String:
	var out: Array = []
	if tier.get("bypass", false):
		out.append(Words.t("Its shots ignore armor padding."))
	if tier.has("pursuit"):
		out.append(Words.t("Hits ranged troops much harder."))
	if tier.has("strongest"):
		out.append(Words.t("Always aims at the healthiest enemy in range."))
	if tier.has("execute"):
		out.append(Words.t("Deals %d%% more damage to enemies below %d%% health.", [int(tier["execute"]["bonus_pct"]), int(tier["execute"]["below_pct"])]))
	if tier.has("leech_pct"):
		out.append(Words.t("Mends itself by %d%% of the damage it deals.", int(tier["leech_pct"])))
	if tier.has("bounty"):
		out.append(Words.t("Coins for every enemy it fells: %d.", int(tier["bounty"])))
	if tier.has("splash"):
		var s: Dictionary = tier["splash"]
		out.append(Words.t("Its hits burst: up to %d more enemies within %s take %d%% of the damage.", [int(s["targets"]), AbilityText.tiles(cat, int(s["radius_units"])), int(s["pct"])]))
	if tier.has("chain"):
		var c: Dictionary = tier["chain"]
		out.append(Words.t("Each shot jumps on to up to %d more enemies, %d%% weaker every time.", [int(c["jumps"]), int(c["falloff_pct"])]))
	if tier.has("effect"):
		out.append(_effect(cat, tier["effect"]))
	if tier.has("aid"):
		out.append(_aid(cat, tier["aid"]))
	return " ".join(out)


static func _effect(cat: RefCounted, e: Dictionary) -> String:
	var n := int(e["amount"])
	var time := AbilityText.secs(cat, int(e["ticks"]))
	var who := Words.t("the enemy it hits")
	if int(e["targets"]) > 1:
		who = Words.t("up to %d enemies within %s of the hit", [int(e["targets"]), AbilityText.tiles(cat, int(e["radius_units"]))])
	var every := AbilityText.secs(cat, int(e["every_ticks"]))
	match str(e["kind"]):
		"curse":
			return Words.t("Curses %s: their attacks miss %d%% of the time for %s.", [who, n, time])
		"chill":
			return Words.t("Slows %s by %d%% for %s.", [who, n, time])
		"poison":
			return Words.t("Poisons %s: %d health lost per second for %s, straight through armor.", [who, n, time])
		"mark":
			return Words.t("Marks %s: %d%% more damage taken for %s.", [who, n, time])
		"sunder":
			return Words.t("Corrodes %s: %d less armor padding for %s.", [who, n, time])
		"weak":
			return Words.t("Weakens %s: %d%% less damage dealt for %s.", [who, n, time])
		"stun":
			return Words.t("Every %s its hit stuns %s for %s.", [every, who, time])
		"snare":
			return Words.t("Every %s its hit roots %s to the spot for %s.", [every, who, time])
		"fear":
			return Words.t("Every %s its hit scares %s away for %s.", [every, who, time])
	return ""


static func _aid(cat: RefCounted, e: Dictionary) -> String:
	var n := int(e["amount"])
	var most := int(e["targets"])
	var reach := AbilityText.tiles(cat, int(e["radius_units"]))
	var time := AbilityText.secs(cat, int(e["ticks"]))
	var every := AbilityText.secs(cat, int(e["every_ticks"]))
	match str(e["kind"]):
		"haste":
			return Words.t("When it fires, up to %d friends within %s attack %d%% faster for %s.", [most, reach, n, time])
		"guard":
			return Words.t("When it fires, up to %d friends within %s take %d%% less damage for %s.", [most, reach, n, time])
		"ward":
			return Words.t("In a fight, every %s it shields up to %d friends within %s from the next %d damage, for %s.", [every, most, reach, n, time])
		"mend":
			return Words.t("In a fight, every %s it heals up to %d hurt friends within %s for %d health.", [every, most, reach, n])
		"repair":
			return Words.t("In a fight, every %s it repairs up to %d of your team's towers within %s for %d health.", [every, most, reach, n])
	return ""
