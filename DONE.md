# Done

Finished work. Do not redo it.

## 2026-12-11

- Agent notes in `AGENTS.md`, open queue in `TASKS.md`, finished work in this file.
- Pure screen math: comfort point short of the cursor, outer-edge padding, walk across touching displays, hop across a gap.
- Pet state machine: hidden when ChatGPT is closed, frozen while the user is active, walk after idle, settle at the comfort distance, including onto another display.
- Idle time from the system input clock and the cursor in screen coordinates.
- Menu-bar paw icon with Quit.
- LaunchAgent install and uninstall so the watcher starts at login.
- Unit tests for geometry and behavior.

## 2026-12-11 — move ChatGPT's pet

- Removed the pet drawn by this app. ChatGPT already has the figure.
- Read that pet's saved anchor from `~/.codex/.codex-global-state.sqlite`.
- After idle, drag that pet toward the cursor and stop short of it, by posting pointer events only to the ChatGPT process.
- Ask for Accessibility, which those events need. macOS shows this as Device Control and Data Access. The running copy has to be the Pet Walker app, not a loose binary.
- Pointer events have to go through the window server. Events sent only to the ChatGPT process never reach the figure. The pointer is hidden for the walk and put back afterward.

## 2026-12-11 — keep the pointer where the user left it

- The walk aims at the cursor from before the gesture. It no longer chases the pointer after that pointer has been moved onto the pet.
- Each event is held just long enough for ChatGPT to accept it, then the pointer is put back before it is shown. A pointer still on the last event is returned, not treated as the user taking the mouse.
- The first drag step moves sideways so ChatGPT plays its own running pose. The button stays down until the pet settles.

## 2026-12-11 — Kurogane is this app's own figure

- Stopped dragging ChatGPT's pet. That drag had to take the pointer, and the only use of that pet was opening Codex.
- Draw Kurogane on a transparent panel. He walks by moving his own window, so the pointer stays where the user left it.
- A click opens Codex with `codex://launch`. Dragging him remembers the spot.
- Idle, comfort distance, and the screen math are unchanged. His walk is slower, matching an unhurried gait.
- Interruptions get a lifted chin and a slow blink. Arriving, or a click, gets a small nod.

## 2026-12-11 — performances worth watching

- Five idle clips, a walk, a typing mock, and a talking mock. Names and image-generation instructions are in `README.md`.
- Import Animation… takes a 30-frame PNG sheet, or a GIF, WebP, or TIFF, and stores it for that clip.
- He roams across the current screen with no errand. Typing near him plays `mock-type`. A stretch of microphone capture plays `mock-talk`.
- The idle comfort walk is unchanged and takes over from roaming.

## 2026-12-11 — bundled sprite sheets and pet name

- Bundled eight right-facing transparent PNG sheets with 30 frames each. Imported clips still override the matching sheet.
- Added **Rename Pet…** to the shield menu. The name is saved across launches, and an empty name restores Kurogane.
- Verified that a packaged app loads the sheets, an imported replacement plays immediately, and roaming moves the panel while the pointer stays in place. Simulated typing and microphone activity selected the matching clips.

## 2026-12-11 — sprite size

- Added **Sprite Size…** to the shield menu. Its live slider scales the figure from 50% to 200% and saves the selected size.
- Verified that resizing keeps the figure centered when space allows, fits it within outer display edges, and restores the selected size at launch.

## 2026-12-11 — uninterrupted performances and reactions

- Queued hover, typing, and microphone reactions at clip boundaries and put all five idles in rotation. Added an animation preview menu.
- Restaged the hover, nod, pauldron, typing, and talking sheets. Added a reusable idle slot with Kurogane's sword-sharpening routine and a foreground-window peek.
- Switched microphone detection to Core Audio input-stream activity on supported systems. Window peeking uses foreground window geometry.
- Followed the saved cursor position once per idle period and spaced out occasional roaming while the user is active.
- Verified complete reactions with simulated input, live foreground window geometry, and cursor travel without pointer movement.

## 2026-12-11 — pickup, flick, and animation folders

- Added four animation slots for being picked up, thrown, falling, and getting up. Dragging plays the pickup clip. A fast release carries the figure to the edge of its release display, then it falls and recovers.
- Switched the shield menu to folder import and generic preview names. Folder imports validate the named sheets before replacing their slots.
- Added a copy-ready prompt to the README with the triggers and sprite-sheet requirements for all 14 slots.
- Verified click, slow drop, fast release, edge impact, descent, recovery, and folder import, including rejection of duplicate and unreadable sheets.
