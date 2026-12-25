extends RefCounted

# type: gun, key, med, armor, helmet, bag, att, ammo, loot
const DATA = {
	"p9": {"type": "gun", "name": "P9 Pistol", "mag": 12, "rate": 0.18, "dmg": 30, "spread": 0.02, "pellets": 1, "auto": false, "reload": "mag", "len": 0.22},
	"wasp": {"type": "gun", "name": "Wasp SMG", "mag": 30, "rate": 0.07, "dmg": 24, "spread": 0.045, "pellets": 1, "auto": true, "reload": "mag", "len": 0.36},
	"ranger": {"type": "gun", "name": "Ranger Carbine", "mag": 30, "rate": 0.1, "dmg": 36, "spread": 0.02, "pellets": 1, "auto": true, "reload": "mag", "len": 0.6},
	"hammer": {"type": "gun", "name": "Hammer Battle Rifle", "mag": 20, "rate": 0.15, "dmg": 52, "spread": 0.018, "pellets": 1, "auto": true, "reload": "mag", "len": 0.7},
	"breacher": {"type": "gun", "name": "Breacher Shotgun", "mag": 6, "rate": 0.3, "dmg": 18, "spread": 0.09, "pellets": 8, "auto": false, "reload": "pump", "len": 0.65},
	"longshot": {"type": "gun", "name": "Longshot Bolt Rifle", "mag": 5, "rate": 0.4, "dmg": 130, "spread": 0.003, "pellets": 1, "auto": false, "reload": "bolt", "len": 0.85},
	"lmg": {"type": "gun", "name": "Anvil LMG", "mag": 75, "rate": 0.085, "dmg": 34, "spread": 0.05, "pellets": 1, "auto": true, "reload": "mag", "len": 0.75},

	"reddot": {"type": "att", "name": "Red Dot", "color": Color(0.9, 0.2, 0.2)},
	"suppressor": {"type": "att", "name": "Suppressor", "color": Color(0.15, 0.15, 0.15)},
	"laser": {"type": "att", "name": "Laser", "color": Color(0.2, 1.0, 0.2)},
	"foregrip": {"type": "att", "name": "Foregrip", "color": Color(0.4, 0.3, 0.2)},
	"extmag": {"type": "att", "name": "Extended Mag", "color": Color(0.5, 0.5, 0.6)},
	"light": {"type": "att", "name": "Weapon Light", "color": Color(1.0, 0.95, 0.7)},

	"key_red": {"type": "key", "name": "Red Keycard", "color": Color(0.9, 0.1, 0.1)},
	"key_blue": {"type": "key", "name": "Blue Keycard", "color": Color(0.1, 0.3, 1.0)},
	"key_yellow": {"type": "key", "name": "Yellow Keycard", "color": Color(1.0, 0.85, 0.1)},

	"bandage": {"type": "med", "name": "Bandage", "heal": 5, "cures": ["bleed"], "color": Color(0.95, 0.95, 0.9)},
	"nar": {"type": "med", "name": "NAR Trauma Kit", "heal": 35, "cures": ["bleed"], "color": Color(0.7, 0.1, 0.1)},
	"medkit": {"type": "med", "name": "Medkit", "heal": 70, "cures": [], "color": Color(0.2, 0.5, 0.25)},
	"splint": {"type": "med", "name": "Splint", "heal": 0, "cures": ["fracture"], "color": Color(0.7, 0.55, 0.3)},
	"painkiller": {"type": "med", "name": "Painkillers", "heal": 0, "cures": [], "boost": 60.0, "color": Color(0.9, 0.6, 0.1)},
	"stim": {"type": "med", "name": "Stim Injector", "heal": 25, "cures": ["bleed", "fracture"], "boost": 30.0, "color": Color(0.1, 0.8, 0.9)},

	"nvg": {"type": "nvg", "name": "Night Vision Goggles", "color": Color(0.12, 0.13, 0.1)},

	"water": {"type": "med", "name": "Water Bottle", "heal": 0, "cures": [], "drink": 50.0, "color": Color(0.3, 0.6, 1.0)},
	"soda": {"type": "med", "name": "Soda Can", "heal": 0, "cures": [], "drink": 30.0, "eat": 5.0, "color": Color(0.8, 0.1, 0.15)},
	"beans": {"type": "med", "name": "Canned Beans", "heal": 0, "cures": [], "eat": 45.0, "color": Color(0.6, 0.45, 0.2)},
	"ration": {"type": "med", "name": "Army Ration", "heal": 5, "cures": [], "eat": 70.0, "drink": 10.0, "color": Color(0.35, 0.38, 0.2)},

	"vest_soft": {"type": "armor", "name": "Soft Vest", "block": 0.2, "dur": 60, "color": Color(0.25, 0.28, 0.3)},
	"vest_plate": {"type": "armor", "name": "Plate Carrier", "block": 0.4, "dur": 110, "color": Color(0.35, 0.3, 0.18)},
	"vest_heavy": {"type": "armor", "name": "Juggernaut Rig", "block": 0.6, "dur": 180, "color": Color(0.12, 0.13, 0.12)},
	"helm_cap": {"type": "helmet", "name": "Bump Helmet", "block": 0.15, "dur": 30, "color": Color(0.3, 0.3, 0.25)},
	"helm_combat": {"type": "helmet", "name": "Combat Helmet", "block": 0.35, "dur": 60, "color": Color(0.2, 0.25, 0.15)},
	"helm_face": {"type": "helmet", "name": "Visor Helmet", "block": 0.55, "dur": 100, "color": Color(0.08, 0.08, 0.1)},

	"bag_sling": {"type": "bag", "name": "Sling Bag", "cap": 6, "color": Color(0.3, 0.25, 0.15)},
	"bag_day": {"type": "bag", "name": "Day Pack", "cap": 12, "color": Color(0.15, 0.25, 0.15)},
	"bag_raid": {"type": "bag", "name": "Raid Backpack", "cap": 20, "color": Color(0.1, 0.1, 0.12)},

	"ammo": {"type": "ammo", "name": "Ammo Tin +60", "color": Color(0.25, 0.3, 0.1)},
	"watch": {"type": "loot", "name": "Gold Watch", "value": 800, "color": Color(1.0, 0.8, 0.2)},
	"drive": {"type": "loot", "name": "Data Drive", "value": 1500, "color": Color(0.2, 0.2, 0.8)},
	"fuel": {"type": "loot", "name": "Fuel Can", "value": 300, "color": Color(0.6, 0.15, 0.05)},
	"idol": {"type": "loot", "name": "Jade Idol", "value": 5000, "color": Color(0.1, 0.8, 0.4)},
}

const COMMON = ["water", "water", "soda", "beans", "beans", "ration", "bandage", "bandage", "nar", "splint", "painkiller", "ammo", "ammo", "fuel", "watch", "vest_soft", "helm_cap", "bag_sling", "p9", "wasp", "laser", "light", "foregrip"]
const RARE = ["ranger", "hammer", "breacher", "longshot", "lmg", "reddot", "suppressor", "extmag", "vest_plate", "vest_heavy", "helm_combat", "helm_face", "bag_day", "bag_raid", "medkit", "stim", "drive", "idol"]


static func make(id):
	var d = DATA[id]
	var item = {"id": id}
	if d.type == "gun":
		item["att"] = []
		item["ammo"] = d.mag
		item["mag_in"] = true
		item["ready"] = true
	elif d.type == "armor" or d.type == "helmet":
		item["dur"] = d.dur
	elif d.type == "bag":
		item["inside"] = []
	return item


static func capacity(gun):
	var cap = DATA[gun.id].mag
	if "extmag" in gun.att:
		cap = int(cap * 1.5)
	return cap
