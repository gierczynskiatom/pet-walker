# Pet Walker

Pet Walker draws a desktop pet on macOS. Kurogane is the bundled character. Click him to open Codex, drag to pick him up, or release a quick drag to flick him. A flick carries him to the edge of the display where you released him. He falls to the bottom of the usable screen and gets back up.

In the shield menu, choose **Preview Animation** to play any slot, **Rename Pet…** to change the displayed name, or **Sprite Size…** to adjust the size from 50% to 200%.

## Import a pet

Choose **Import Animation Folder…** from the shield menu and select the folder containing the animation files. Put the files directly inside the folder. The filenames in the template below select the slots. A complete folder replaces every performance. A partial folder updates the slots it contains. The app saves the imported sheets across launches.

Use one supported file per slot. Transparent PNG is preferred. A 5040 × 224 PNG strip of 30 frames or a supported animated GIF, WebP, or TIFF also works. The template describes the preferred sheet format.

## Copy-ready prompt for generating a new pet

Replace the bracketed fields and paste the block into ChatGPT, Codex, or another tool that can create and save images. Include a reference image if you have one.

```text
Create a complete Pet Walker animation folder for this desktop pet.

Character and visual reference: [species or character design, silhouette, colors, clothing, attached reference]
Personality: [how the pet responds to attention, interruption, boredom, and surprise]
Style: [art style and line weight]

Design the poses and expressions yourself to suit this character. The list below tells you when each animation plays. Make the five idles distinct. Keep reactions readable when the pet is only 84 × 112 points on screen.

Deliver 14 separate PNG files in one folder, using the exact filenames below. Each file is one transparent 1008 × 1120 sprite sheet. Arrange 30 frames in 6 columns by 5 rows, read left to right and top to bottom. Each cell is exactly 168 × 224 pixels. Use real alpha transparency. Omit gutters, borders, captions, labels, floors, scenery, and cast shadows.

Keep one consistent character model, camera, scale, and horizontal anchor. The neutral standing pose is centered, facing right, with the feet about 13 pixels above the bottom of the cell. Keep every pose inside its cell. Pet Walker mirrors the artwork when needed and moves the window for walking, dragging, flight, and falling. Animate the pose within the cell. Leave the screen movement to the app.

Files and triggers

- idle-still.png (Idle 1, 12 fps) — Plays as the first idle, then recurs in the five-idle rotation.
- idle-adjust.png (Idle 2, 12 fps) — Plays as the second idle while the pet is standing around.
- idle-breath.png (Idle 3, 12 fps) — Plays as the third idle while the pet is standing around.
- idle-nod.png (Idle 4 / Click, 12 fps) — Plays as the fourth idle and also when the pet is clicked.
- idle-special.png (Idle 5, 8 fps) — Plays as the fifth idle while the pet is standing around.
- idle-inspect.png (Hover, 12 fps) — Plays when the pointer enters the pet's panel.
- walk.png (Walk, 10 fps) — Plays while the pet moves on its own, either toward the cursor or while roaming.
- mock-type.png (Typing Reaction, 14 fps) — Plays when typing starts with the pointer near the pet.
- mock-talk.png (Microphone Reaction, 12 fps) — Plays when another app has kept an audio input active for about one second.
- window-peek.png (Window Peek, 12 fps) — Plays when the pet is near the edge of the foreground app's window.
- pickup.png (Picked Up, 12 fps) — Plays as soon as the user begins dragging the pet and loops until release.
- throw.png (Thrown, 14 fps) — Plays after release of a fast drag and loops until the pet hits an edge of the display.
- fall.png (Fall, fitted to the descent) — Begins at the edge impact and plays once while the pet falls to the bottom of the screen.
- recover.png (Get Up, 12 fps) — Plays once after landing, before the pet returns to its normal activity.

Make the walk, pickup, and throw loops seamless. Start and end the five idles and the stationary reactions in the shared neutral pose. Make the first frame of recover.png match the final landing pose of fall.png, and end recover.png in the neutral pose. Use distinct silhouettes for being held, being thrown, falling, and standing again.

Save actual image files, one sheet per slot, with no combined contact sheet. Validate the alpha channel, dimensions, and frame order before delivery. If your image tool cannot produce an exact sprite grid directly, render the frames separately and assemble the sheets on the specified grid.
```
