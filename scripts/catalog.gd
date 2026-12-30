class_name Catalog
## Everything you can own. Add a gun or attachment here and it appears in the shop.
## Gun positions are in metres from the middle of the grip. Forward is -Z, up is +Y.

const GUNS := {
	"pistol": {
		"name": "P9 Pistol", "price": 0, "mag_size": 15, "rpm": 450.0, "auto": false, "speed": 370.0, "damage": 36.0,
		"zero": 15.0, "recoil": 5.0, "kick": 0.022, "sound": "pistol",
		"muzzle": Vector3(0, 0.076, -0.152), "well": Vector3(0, -0.062, 0.034),
		"support": Vector3(0, -0.01, -0.035), "aim_with_support": false,
		"slide": Vector3(0, 0.08, 0.035), "slide_travel": 0.035,
		"optic": Vector3(0, 0.094, 0.018), "optic_on_slide": true, "iron_height": 0.100,
		"eject": Vector3(0.015, 0.085, -0.03),
	},
	"rifle": {
		"name": "K4 Rifle", "price": 800, "mag_size": 30, "rpm": 700.0, "auto": true, "speed": 880.0, "damage": 45.0,
		"zero": 25.0, "recoil": 2.6, "kick": 0.016, "sound": "rifle",
		"muzzle": Vector3(0, 0.072, -0.56), "well": Vector3(0, 0.02, -0.085),
		"support": Vector3(0, 0.055, -0.31), "aim_with_support": true,
		"slide": Vector3(0, 0.105, 0.105), "slide_travel": 0.07,
		"optic": Vector3(0, 0.112, -0.03), "optic_on_slide": false, "iron_height": 0.143,
		"eject": Vector3(0.025, 0.08, -0.04),
	},
	# Model by TastyTony, CC BY 4.0: see CREDITS.md
	"iws": {
		"name": "IWS Rifle", "price": 2000, "mag_size": 20, "rpm": 580.0, "auto": true, "speed": 900.0, "damage": 65.0,
		"zero": 25.0, "recoil": 4.0, "kick": 0.020, "sound": "heavy",
		"muzzle": Vector3(0, 0.080, -0.638), "well": Vector3(0, 0.002, -0.132),
		"support": Vector3(0, 0.055, -0.36), "aim_with_support": true,
		"slide": Vector3(-0.034, 0.062, -0.064), "slide_travel": 0.075,
		"optic": Vector3(0, 0.112, -0.03), "optic_on_slide": false, "iron_height": 0.143,
		"eject": Vector3(0.025, 0.08, -0.12),
	},
}

const PARTS := {
	"red_dot": {"name": "Red Dot Sight", "price": 250, "slot": "optic", "info": "Put the dot on it. Pull the trigger."},
	"suppressor": {"name": "Suppressor", "price": 300, "slot": "muzzle", "info": "Quieter, with a bit less kick."},
}

static func info(id: String) -> Dictionary:
	return GUNS[id] if GUNS.has(id) else PARTS[id]
