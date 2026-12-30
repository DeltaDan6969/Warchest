# Warchest

A VR shooter for Meta Quest 3, made with Godot 4.7.2. "Warchest" is a working title.
Shoot, earn cash, and spend it on guns and attachments.

**Now (0.1.2): the shooting range.** A pistol, a rifle, a red dot, a suppressor, paper, steel and moving targets, a 30-second drill and a shop.

**Next:** a 200 m map with enemies, then 500 m with a buggy, then 1 km with more vehicles, then co-op.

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

## For developers

- `scripts/catalog.gd` lists everything that can be bought. New guns, parts and later vehicles start there.
- `scripts/bank.gd` holds cash and unlocks, `weapon.gd` how guns work, `hand.gd` the controllers, `shots.gd` bullets, `main.gd` the range.
- Shapes and sounds are made in code (`models.gd`, `sfx.gd`), so there are no outside assets.
- Test: `godot --headless --path . res://tests/play_test.tscn`. It plays the range with pretend hands. Add `-- shots` with a display to save pictures in `build/pictures`.
- Build: install the Android build template from Godot's Project menu, then export the "Quest" preset. Set the `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` (`warchest`) and `_PASSWORD` environment variables. This repo is public, so never commit the signing key or its password.
- `addons/godotopenxrvendors` is the [Godot OpenXR Vendors plugin](https://github.com/GodotVR/godot_openxr_vendors) 5.2.1, under its own licence.
