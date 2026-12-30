Rebuilds the soldiers. Only needed to change them.

1. Get `Assets/Avatars/Professions/Military_Male_01`, `_03` and `_04`, and `m_run_neutral`, `m_walk_neutral` and `m_crouch_idle` from
   `Assets/Animations`, out of https://github.com/microsoft/Microsoft-Rocketbox
2. `python3 atlas.py <that folder> <project>/out` makes the textures.
3. Put the .fbx files and `build.gd` in an empty Godot project, open it once, then run `godot --headless --path <project> --script build.gd`.
4. Copy `out/*.res` and `out/*.scn` to `models/`, and `out/*.webp` to `textures/`.
