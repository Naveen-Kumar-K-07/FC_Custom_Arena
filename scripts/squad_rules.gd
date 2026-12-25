extends RefCounted
## Original formation geometry and squad rules, independent of UI and disk.
const FORMATIONS = ["4-3-3", "4-2-3-1", "4-4-2", "3-5-2"]
const STARTERS = 11
const SUBS = 7
const SLOT_COUNT = STARTERS + SUBS
# [Slot label, natural role, x, y]. Attack is towards the top.
const LAYOUTS = {
	"4-3-3": [
		["GK","GK",0.5,0.89], ["LB","LB",0.13,0.70], ["LCB","CB",0.38,0.70],
		["RCB","CB",0.62,0.70], ["RB","RB",0.87,0.70], ["CDM","CDM",0.5,0.52],
		["LCM","CM",0.27,0.35], ["RCM","CM",0.73,0.35],
		["LW","LW",0.15,0.14], ["ST","ST",0.5,0.14], ["RW","RW",0.85,0.14]],
	"4-2-3-1": [
		["GK","GK",0.5,0.89], ["LB","LB",0.13,0.70], ["LCB","CB",0.38,0.70],
		["RCB","CB",0.62,0.70], ["RB","RB",0.87,0.70], ["LDM","CDM",0.35,0.49],
		["RDM","CDM",0.65,0.49], ["LM","LM",0.15,0.29], ["CAM","CAM",0.5,0.29],
		["RM","RM",0.85,0.29], ["ST","ST",0.5,0.10]],
	"4-4-2": [
		["GK","GK",0.5,0.89], ["LB","LB",0.13,0.70], ["LCB","CB",0.38,0.70],
		["RCB","CB",0.62,0.70], ["RB","RB",0.87,0.70], ["LM","LM",0.13,0.43],
		["LCM","CM",0.38,0.43], ["RCM","CM",0.62,0.43], ["RM","RM",0.87,0.43],
		["LST","ST",0.35,0.15], ["RST","ST",0.65,0.15]],
	"3-5-2": [
		["GK","GK",0.5,0.89], ["LCB","CB",0.23,0.70], ["CB","CB",0.5,0.70],
		["RCB","CB",0.77,0.70], ["LDM","CDM",0.33,0.50], ["RDM","CDM",0.67,0.50],
		["LM","LM",0.10,0.32], ["CAM","CAM",0.5,0.32], ["RM","RM",0.90,0.32],
		["LST","ST",0.35,0.13], ["RST","ST",0.65,0.13]]
}
# Related roles are deliberately directional (e.g. fullback -> wingback).
const RELATED = {
	"GK": [], "CB": ["LB","RB","CDM"], "LB": ["LWB","CB"], "RB": ["RWB","CB"],
	"LWB": ["LB","LM","LW"], "RWB": ["RB","RM","RW"],
	"CDM": ["CM","CB"], "CM": ["CDM","CAM"], "CAM": ["CM","LW","RW","ST"],
	"LM": ["LW","LWB","CM"], "RM": ["RW","RWB","CM"],
	"LW": ["LM","CAM","ST"], "RW": ["RM","CAM","ST"], "ST": ["CAM","LW","RW"]
}

static func empty_lineup() -> Array[String]:
	var lineup: Array[String] = []
	lineup.resize(SLOT_COUNT)
	lineup.fill("")
	return lineup

static func role_for(formation: String, slot: int) -> String:
	if not LAYOUTS.has(formation) or slot < 0 or slot >= STARTERS:
		return ""
	return LAYOUTS[formation][slot][1]

static func label_for(formation: String, slot: int) -> String:
	if slot >= STARTERS and slot < SLOT_COUNT:
		return "SUB %d" % (slot - STARTERS + 1)
	if slot >= 0 and slot < STARTERS and LAYOUTS.has(formation):
		return LAYOUTS[formation][slot][0]
	return ""

static func fit(natural: String, desired: String) -> int:
	if desired.is_empty():
		return 0
	if natural == desired:
		return 2
	if natural in RELATED.get(desired, []):
		return 1
	return 0

static func fit_name(value: int) -> String:
	return ["Out of position", "Related position", "Natural position"][clampi(value, 0, 2)]

static func index_players(records: Array) -> Dictionary:
	var table: Dictionary = {}
	for p in records:
		table[p.id] = p
	return table

static func auto_pick(formation: String, records: Array) -> Array[String]:
	var result := empty_lineup()
	if not LAYOUTS.has(formation):
		return result
	var sorted: Array = records.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.ovr > b.ovr if a.ovr != b.ovr else a.id < b.id
	)
	var used: Dictionary = {}
	# Exact matches before related roles; never let a lower-fit assignment take an
	# exact-fit player. Then fill remaining positions, preferring OVR over empty.
	for level in [2, 1, 0]:
		for slot in range(STARTERS):
			if not result[slot].is_empty():
				continue
			var desired := role_for(formation, slot)
			# Avoid putting an outfield player at GK (or a GK outfield) automatically.
			for p in sorted:
				if used.has(p.id) or (p.position == "GK") != (desired == "GK"):
					continue
				if fit(p.position, desired) == level:
					result[slot] = p.id
					used[p.id] = true
					break
	var sub := STARTERS
	for p in sorted:
		if sub >= SLOT_COUNT:
			break
		if not used.has(p.id):
			result[sub] = p.id
			used[p.id] = true
			sub += 1
	return result

static func metrics(formation: String, lineup: Array, table: Dictionary) -> Dictionary:
	var starters: Array = []
	var sum_ovr := 0
	var count := 0
	var bench_count := 0
	var slot_points: Array[int] = []
	var slot_fit: Array[int] = []
	for slot in range(STARTERS):
		var p: Dictionary = table.get(lineup[slot], {})
		starters.append(p)
		if not p.is_empty():
			count += 1
			sum_ovr += int(p.ovr)
	for slot in range(STARTERS, SLOT_COUNT):
		if table.has(lineup[slot]):
			bench_count += 1
	var total := 0
	for slot in range(STARTERS):
		var p: Dictionary = starters[slot]
		var points := 0
		var compatibility := 0
		if not p.is_empty():
			compatibility = fit(p.position, role_for(formation, slot))
			points = compatibility
			if compatibility > 0:
				for field in ["club", "nation", "league"]:
					for other in range(STARTERS):
						if slot != other and not starters[other].is_empty() and p[field] == starters[other][field]:
							points += 1
							break
		total += points
		slot_fit.append(compatibility)
		slot_points.append(points)
	return {
		"ovr": 0 if count == 0 else roundi(float(sum_ovr) / count),
		"starters": count, "bench": bench_count, "chemistry": total,
		"chemistry_percent": roundi(100.0 * total / (STARTERS * 5)),
		"points": slot_points, "fit": slot_fit
	}
