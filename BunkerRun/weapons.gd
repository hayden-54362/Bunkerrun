extends RefCounted

# Weapon rules: categories, attachment slots, compatibility, handling and stats

const Items = preload("res://items.gd")

# Which attachments each gun accepts. One attachment per slot.
const FITS = {
	"p9": ["reddot", "suppressor", "laser", "light", "extmag"],
	"stinger": ["reddot", "suppressor", "laser", "extmag", "drum"],
	"wasp": ["reddot", "holo", "suppressor", "foregrip", "anglegrip", "laser", "light", "extmag", "drum"],
	"ranger": ["reddot", "holo", "scope", "suppressor", "brake", "foregrip", "anglegrip", "laser", "light", "extmag", "drum"],
	"hammer": ["reddot", "holo", "scope", "suppressor", "brake", "foregrip", "anglegrip", "laser", "light", "extmag"],
	"kestrel": ["reddot", "holo", "scope", "suppressor", "brake", "anglegrip", "laser", "light", "extmag"],
	"breacher": ["reddot", "holo", "brake", "foregrip", "laser", "light"],
	"longshot": ["reddot", "scope", "suppressor", "brake", "laser"],
	"lmg": ["reddot", "holo", "suppressor", "brake", "foregrip", "anglegrip", "laser", "light"],
}
const SLOT = {"reddot": "optic", "holo": "optic", "scope": "optic", "suppressor": "muzzle", "brake": "muzzle",
	"foregrip": "grip", "anglegrip": "grip", "laser": "laser", "light": "light", "extmag": "mag", "drum": "mag"}


static func fits(gun_id, att):
	return att in FITS[gun_id]


static func in_slot(gun, slot):
	for att in gun.att:
		if SLOT[att] == slot:
			return att
	return ""


static func fit(gun, att):
	# Returns the attachment that had to come off to make room
	var old = in_slot(gun, SLOT[att])
	if old != "":
		gun.att.erase(old)
	gun.att.append(att)
	return old


static func spread(gun, two_handed):
	var s = Items.DATA[gun.id].spread
	if "foregrip" in gun.att:
		s *= 0.75
	if "reddot" in gun.att:
		s *= 0.75
	if "holo" in gun.att:
		s *= 0.7
	if "scope" in gun.att:
		s *= 0.5
	if two_handed:
		s *= 0.6
	return s


static func recoil(gun, two_handed):
	# Upward kick per shot, in radians
	var r = Items.DATA[gun.id].recoil
	if "brake" in gun.att:
		r *= 0.65
	if "suppressor" in gun.att:
		r *= 0.85
	if "anglegrip" in gun.att:
		r *= 0.7
	if "foregrip" in gun.att:
		r *= 0.85
	if two_handed:
		r *= 0.45
	return r


static func mount(gun_id, att):
	# Where the part sits, relative to the gun hand
	var long = Items.DATA[gun_id].len
	match SLOT[att]:
		"optic": return Vector3(0, 0.065, -0.1)
		"muzzle": return Vector3(0, 0.012, -long - 0.04)
		"grip": return Vector3(0, -0.07, -long * 0.5)
		"laser": return Vector3(0.04, 0, -long * 0.6)
		"light": return Vector3(-0.04, 0, -long * 0.6)
	return Vector3(0, -0.1, -0.09)


static func card(gun):
	var d = Items.DATA[gun.id]
	var parts = []
	for att in gun.att:
		parts.append(Items.DATA[att].name)
	var takes = []
	for att in FITS[gun.id]:
		takes.append(Items.DATA[att].name)
	var lines = "%s  (%s)\nDamage %d%s   Mag %d   %d rpm\nSpread %.1f   Recoil %.1f\n" % [d.name, d.cat, d.dmg,
		" x%d" % d.pellets if d.pellets > 1 else "", Items.capacity(gun), int(60.0 / d.rate),
		spread(gun, false) * 100.0, recoil(gun, false) * 100.0]
	lines += "Fitted: " + (", ".join(parts) if parts else "nothing") + "\nTakes:\n"
	for i in range(0, takes.size(), 4):
		lines += ", ".join(takes.slice(i, i + 4)) + "\n"
	return lines
