# Warchest

A VR shooter for Meta Quest 3, made with Godot 4.7.2. "Warchest" is a working title.
Shoot, earn cash, and spend it on guns and attachments.

**Now (0.3.0):**
- **The village:** a 200 m map. Take the square, then hold it against waves of soldiers who take cover and shoot back. Doors swing open as you walk up, and windows break when shot.
- **The shooting range:** paper, steel and moving targets, and a 30-second drill.
- A pistol, two rifles, a red dot, a suppressor and a shop.

**Next:** more guns and attachments, then a 500 m map with a buggy, then 1 km with more vehicles, then co-op.

## Controls

| Do this | How |
|---|---|
| Pick up and hold | Grip |
| Shoot | Trigger |
| Steady the gun | Grip the front of it with your other hand |
| Drop the magazine | A or X |
| New magazine | Reach to your belt with the other hand and grip, then push it into the gun |
| Load the first round | Pull the slide back, or press B or Y |
| Rifle auto / single | B or Y |
| Fit an attachment | Hold it against the gun |
| Take one off | Other hand: hold the trigger, then grip it |
| Adjust the aim | Press the stick in on your gun hand, tilt with the stick, press again to save. B or Y there turns aim help on or off |
| Walk / turn | Left stick / right stick |
| Run (village) | Press the left stick in |
| Crouch / stand (village) | Right stick down / up |
| Put a gun away (village) | Let go: pistol to your right hip, K4 rifle over your right shoulder, IWS over your left |

## For developers

- `scripts/catalog.gd` lists everything that can be bought. New guns, parts and later vehicles start there.
- `scripts/bank.gd` holds cash and unlocks, `weapon.gd` how guns work, `hand.gd` the controllers, `shots.gd` bullets, `main.gd` the range.
- `doors.gd`, `glass.gd` and `plants.gd` are the village's doors, windows and greenery. `village.gd` builds the map in 50 m sections and knows what blocks you, `battle.gd` runs the fight, `soldier.gd` is the enemy, `place.gd` is what both places share.
- Shapes and sounds are made in code (`models.gd` with `solid.gd` for the guns, `sfx.gd`), and `tools/make_textures.py` makes the textures, and `tools/make_town.py` makes the village's, except the IWS rifle, the soldiers and the tree leaves: see [CREDITS.md](CREDITS.md). To rebuild that one, run `tools/unpack_iws.py`, then `tools/pack_iws.gd`. For the soldiers, see `tools/people`.
- Test: `godot --headless --path . res://tests/play_test.tscn`. It plays the range with pretend hands. `tests/map_test.tscn` does the same for the village, and `tests/look.tscn` takes close-ups of the guns. Add `-- shots` with a display to save pictures in `build/pictures`.
- Build: install the Android build template from Godot's Project menu, then export the "Quest" preset. Set the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` (`warchest`) and `_PASSWORD` environment variables. This repo is public, so never commit the signing key or its password.
- `addons/godotopenxrvendors` is the [Godot OpenXR Vendors plugin](https://github.com/GodotVR/godot_openxr_vendors) 5.2.1, under its own licence.
