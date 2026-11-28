# Animatable Fedor

Open `fedor_parts.blend` in Blender to edit the parts. The original `fedor.blend` and `fedor.glb` are untouched. The new parts keep the original UVs and materials. Both arms are split where they narrow into upper and lower sections; both legs are split into upper leg, lower leg, and shoe.

Godot loads `fedor_parts.glb` into `fedor_rig.tscn`, which has editable children and an `AnimationPlayer`. Open that scene and play `wave_demo` for the shoulder or `bend_demo` for the elbow, knee, and shoe. Keyframe `LeftUpperArm` / `RightUpperArm` at the shoulder, `LeftLowerArm` / `RightLowerArm` at the elbow, `LeftUpperLeg` / `RightUpperLeg` at the hip, `LeftLowerLeg` / `RightLowerLeg` at the knee, and `LeftShoe` / `RightShoe` at the ankle. The `LeftArm` / `RightArm` and `LeftLeg` / `RightLeg` parent pivots still move the whole limb and keep existing animation tracks valid.

The lower arm is a child of the upper arm. The lower leg is a child of the upper leg, and the shoe is a child of the lower leg. Rotating a parent therefore carries the parts below it. After editing `fedor_parts.blend`, export glTF 2.0 as `fedor_parts.glb` again and reimport it in Godot. Keep these object names so animation track paths stay valid.

`room.tscn` now instances `fedor_rig.tscn` in the existing Fedor position. To play a Fedor animation with a camera shot, add an Animation track to the room's `ClipPlayer` targeting `fedor/AnimationPlayer`.

The parts are rigid mesh cuts rather than a skinned skeleton, so larger joint rotations can reveal open seams. Small swings work well; add joint covers or a bone rig later if you need smooth bending.
