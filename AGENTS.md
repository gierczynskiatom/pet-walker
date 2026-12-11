# Pet Walker

You are the agent for this repo. The product draws Kurogane and opens Codex when he is clicked. It does not drag the pet ChatGPT shows, and it does not move the pointer.

## Do not repeat finished work

Read `DONE.md` before changing anything. The screen math and the idle rule are done. Do not rebuild them.

`TASKS.md` is only the open queue. When you finish an item, append it to `DONE.md` with the date and delete it from `TASKS.md`.

## Product

- Kurogane is a steampunk samurai drawn by this app, on a transparent panel. He is not ChatGPT's pet.
- He is haughty and unhurried. Five idle clips, a walk, a typing mock, and a talking mock are described in `README.md`. Imported sheets replace the built-in drawing for that clip.
- This process starts at login. The panel is the figure. A menu-bar shield quits him, opens Codex, and imports animation sheets.
- While the user is active he may drift across the current screen for no reason, then stand and play an idle. A drag keeps him there for a while.
- If the pointer is near him and the user is typing, he plays `mock-type`. If the microphone has been capturing for more than a moment, he plays `mock-talk`.
- After about 10 seconds without keyboard or mouse input, he walks toward the cursor. That walk wins over aimless roaming.
- He stops about 180 points away so he re-enters the field of view and does not cover the pointer.
- If he is already too close, he steps back to that same distance.
- The walk moves his own window. It never posts pointer events and never hides the cursor.
- He can cross displays.
- A click without a drag opens Codex through `codex://launch`.
- His position is the window center in AppKit screen points, saved in UserDefaults (`kurogane.x`, `kurogane.y`).

## Layout

- `Sources/PetWalkerCore` — screen math and the pet state machine. No AppKit. This is the part tests cover.
- `Sources/PetWalker` — draws Kurogane, plays imported frames, opens Codex, idle time, status item.
- The state machine uses AppKit screen points: origin at the bottom-left of the primary display, `y` grows upward.
- `scripts/install.sh` builds a release app at `~/Library/Application Support/PetWalker/PetWalker.app` and loads a LaunchAgent.
- `scripts/uninstall.sh` removes that agent.

## Checks

```sh
swift test
swift run PetWalker -- --preview
./scripts/install.sh
./scripts/uninstall.sh
```

`--preview` treats the user as already idle so Kurogane walks immediately.

Tune distance, speed, and idle time in `WalkerConfig.standard` inside `Sources/PetWalkerCore/Behavior.swift`.
