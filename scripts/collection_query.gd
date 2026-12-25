extends RefCounted
## Pure collection filtering and deterministic sorting.
const SORTS = ["OVR high–low", "OVR low–high", "Name A–Z", "Position"]
static func select(records: Array, owned_ids: Array, category: String, position: String, search: String, owned_only: bool, sort_mode: int) -> Array:
	var result: Array = []
	var needle := search.strip_edges().to_lower()
	for p in records:
		if category != "All" and p.category != category:
			continue
		if position != "All" and p.position != position:
			continue
		if owned_only and not owned_ids.has(p.id):
			continue
		var haystack: String = ("%s %s %s %s %s" % [p.name, p.id, p.club, p.nation, p.league]).to_lower()
		if not needle.is_empty() and not haystack.contains(needle):
			continue
		result.append(p.duplicate(true))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		match sort_mode:
			0:
				if a.ovr != b.ovr: return a.ovr > b.ovr
			1:
				if a.ovr != b.ovr: return a.ovr < b.ovr
			3:
				if a.position != b.position: return a.position < b.position
		if a.name.to_lower() != b.name.to_lower():
			return a.name.to_lower() < b.name.to_lower()
		return a.id < b.id
	)
	return result
