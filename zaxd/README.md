# Camera shots in Godot

`room.tscn` keeps your current scene and camera pose. `ClipPlayer` is a regular AnimationPlayer. Your current `shot_01` has a one-second camera move, so a Movie Maker run closes after roughly one second when the animation finishes.

## Animate a shot

1. Select `ClipPlayer`, choose `shot_01`, and set the animation length to your shot duration. Turn on the camera preview if helpful.
2. At time 0, select `PortraitCamera`, navigate the 3D editor to the desired view, and use **Align Transform with View**. Insert keys for the camera's Position and Rotation tracks in the Animation panel.
3. Move the timeline to the next camera pose, align the camera to that editor view, and insert Position and Rotation keys again. Press Play in the Animation panel to preview from the camera.
4. Use Linear position interpolation for constant travel or Cubic for a softer path. Your current `rotation` property track interpolates Euler angles. If you need shortest-path quaternion rotation, add a dedicated 3D Rotation track. For a precise arc around an object, add a plain `Node3D` pivot at that object, parent the camera under it, keyframe the pivot's Rotation, and keyframe the camera's local Position for distance changes.
5. Duplicate `shot_01` for another shot. Select the shot you want recorded in `ClipPlayer`'s **Autoplay** property. `Movie Quit On Finish` is already enabled, so recording ends when that non-looping animation ends.

To animate a character at the same time, add its tracks to the same `ClipPlayer` animation. If the model already has an AnimationPlayer, add an Animation track that plays that model animation.

## Record at 60 FPS

The project is configured for a 1080 x 1920 viewport, 60 FPS Movie Maker output, and a 540 x 960 desktop preview window. In Godot:

1. Open **Project > Project Settings > Editor > Movie Writer**. Set **Movie File** to a name such as `zaxd/exports/shot_01.avi` for this shot. The project currently uses AVI because it opens in more desktop video players than OGV.
2. Click the **movie reel** icon at the top right of the editor and enable **Movie Maker**.
3. Run `room.tscn` with **F6**. Godot renders every frame at the configured 60 FPS and stops when `ClipPlayer` finishes. Disable Movie Maker when you want a normal preview again.

Godot writes OGV, AVI, or PNG frames. It does not write MP4 directly; convert the AVI to MP4 later if your publishing workflow needs MP4. `shot_01.mp4` in `zaxd/exports` is a converted copy of the current one-second shot.
