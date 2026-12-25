extends RefCounted
## LAN-only protocol, bounded manifests and compact snapshots.
const Game=preload("res://scripts/gameplay_rules.gd")
const Squad=preload("res://scripts/squad_rules.gd")
const Club=preload("res://scripts/club_rules.gd")
const VERSION:=1
const PORT:=24567
const SNAPSHOT_HZ:=20.0
const INPUT_HZ:=30.0
const PLAYER_BYTES:=21
const WORLD_BYTES:=22*PLAYER_BYTES
const ACTIONS=["PASS","THROUGH","SHOOT","CHIP","SWITCH","TACKLE","SLIDE","CLEAR","SKILL"]

static func local_ipv4(address: String, allow_loopback: bool=true) -> bool:
	var ipv4:=address.strip_edges()
	if not ipv4.is_valid_ip_address() or ipv4.contains(":"):
		return false
	var parts:=ipv4.split(".")
	if parts.size()!=4:
		return false
	var a:=int(parts[0])
	var b:=int(parts[1])
	return (a==10 or (a==172 and b>=16 and b<=31) or (a==192 and b==168) or (a==169 and b==254) or (allow_loopback and a==127))

static func safe_text(value: Variant, limit: int) -> bool:
	if not value is String or value.strip_edges().is_empty() or value.length()>limit:
		return false
	for i in range(value.length()):
		var c: int=value.unicode_at(i)
		if c<32 or c==127:
			return false
	return true

static func manifest(formation: String, records: Array, profile: Dictionary) -> Dictionary:
	return clean_manifest({"version":VERSION,"formation":formation,"players":records,"club":profile})

static func bounded_int(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and value==floor(value) and value>=low and value<=high

static func clean_manifest(value: Variant) -> Dictionary:
	if not value is Dictionary or value.get("version")!=VERSION or not value.get("formation") in Squad.FORMATIONS:
		return {}
	if not value.get("players") is Array or value.players.size()!=11 or not Club.validate(value.get("club")).is_empty():
		return {}
	var roster:Array=[]
	var ids:Dictionary={}
	for item in value.players:
		if not item is Dictionary or not safe_text(item.get("id"),64) or not safe_text(item.get("name"),48):
			return {}
		if ids.has(item.id) or not item.get("position") is String or not safe_text(item.position,8):
			return {}
		if not bounded_int(item.get("ovr"),120,130) or not item.get("attributes") is Dictionary:
			return {}
		var attributes:Dictionary={}
		for stat in Game.STAT_NAMES:
			var rating: Variant=item.attributes.get(stat)
			if not bounded_int(rating,0,150):
				return {}
			attributes[stat]=int(rating)
		ids[item.id]=true
		roster.append({"id":item.id,"name":item.name,"position":item.position,"ovr":int(item.ovr),"attributes":attributes,"guest":item.get("guest",false)==true})
	return {"version":VERSION,"formation":value.formation,"players":roster,"club":Club.normalize(value.club)}

static func kit_distance(a: Dictionary,b: Dictionary) -> float:
	var x:=Color(a.shirt)
	var y:=Color(b.shirt)
	return Vector3(x.r-y.r,x.g-y.g,x.b-y.b).length()

static func choose_away_kit(home: Dictionary,away_club: Dictionary) -> Dictionary:
	var kit: Dictionary=away_club.kits.home
	if kit_distance(home,kit)>=0.55:
		return kit
	kit=away_club.kits.away
	if kit_distance(home,kit)>=0.55:
		return kit
	# Distinct neutral fixture kit when both saved designs clash.
	var dark:=Color(home.shirt).get_luminance()>0.38
	return {"pattern":"Hoops","shirt":"#172438" if dark else "#F0E9D9","accent":"#7EA9CD" if dark else "#B44F49","trim":"#DBBA72","shorts":"#172438" if dark else "#E7E2D6","socks":"#7EA9CD" if dark else "#B44F49"}

static func valid_vector(value: Vector2) -> bool:
	return is_finite(value.x) and is_finite(value.y) and value.length_squared()<=4.0

static func finite_3(value: Variant) -> bool:
	return value is Vector3 and value.is_finite()

static func encode_players(players: Array) -> PackedByteArray:
	var result:=PackedByteArray()
	result.resize(WORLD_BYTES)
	for i in range(22):
		var p: CharacterBody3D=players[i]
		var o:=i*PLAYER_BYTES
		var pos:=p.global_position
		result.encode_s16(o,clampi(roundi(pos.x*100),-32767,32767))
		result.encode_s16(o+2,clampi(roundi(pos.y*100),-32767,32767))
		result.encode_s16(o+4,clampi(roundi(pos.z*100),-32767,32767))
		result.encode_s16(o+6,roundi(wrapf(p.rotation.y,-PI,PI)*1000))
		result.encode_s16(o+8,roundi(clampf(p.velocity.x,-12,12)*100))
		result.encode_s16(o+10,roundi(clampf(p.velocity.z,-12,12)*100))
		result.encode_u8(o+12,roundi(clampf(p.stamina,0,1)*255))
		result.encode_u8(o+13,roundi(clampf(p.slide_time/0.32,0,1)*255))
		result.encode_u8(o+14,roundi(clampf(p.kick_time/0.24,0,1)*255))
		result.encode_u8(o+15,roundi(clampf(p.kick_power,0,1)*255))
		result.encode_u8(o+16,roundi(clampf(p.skill_time/0.34,0,1)*255))
		result.encode_u8(o+17,1 if p.skill_side>=0 else 0)
		result.encode_u8(o+18,roundi(clampf(p.keeper_dive/0.42,0,1)*255))
		result.encode_u8(o+19,clampi(roundi(p.keeper_side)+1,0,2))
		result.encode_u8(o+20,1 if p.keeper_holding else 0)
	return result

static func decode_player(bytes: PackedByteArray, i: int) -> Dictionary:
	if bytes.size()!=WORLD_BYTES or i<0 or i>=22:
		return {}
	var o:=i*PLAYER_BYTES
	return {"position":Vector3(bytes.decode_s16(o),bytes.decode_s16(o+2),bytes.decode_s16(o+4))/100.0,
		"yaw":bytes.decode_s16(o+6)/1000.0,"velocity":Vector3(bytes.decode_s16(o+8),0,bytes.decode_s16(o+10))/100.0,
		"stamina":bytes.decode_u8(o+12)/255.0,"slide":bytes.decode_u8(o+13)*0.32/255.0,
		"kick":bytes.decode_u8(o+14)*0.24/255.0,"power":bytes.decode_u8(o+15)/255.0,
		"skill":bytes.decode_u8(o+16)*0.34/255.0,"skill_side":1.0 if bytes.decode_u8(o+17)>0 else -1.0,
		"dive":bytes.decode_u8(o+18)*0.42/255.0,"keeper_side":float(bytes.decode_u8(o+19)-1),"holding":bytes.decode_u8(o+20)>0}
