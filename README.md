# RUSTBOUND

Top-down 2D looter-shooter RPG for Android. Cel-shaded, inked-outline art
direction in the spirit of Borderlands. Built with Godot 4.8 (GDScript,
gl_compatibility renderer).

Design docs live in `docs/`. Start with `docs/GAME_DESIGN.md`.

## Layout

    scenes/      Godot scenes (.tscn)         world/ actors/ combat/ ui/ loot/
    scripts/     GDScript                     core/ actors/ combat/ loot/ ui/ world/ data/
    shaders/     cel outline, hit flash, halftone
    assets/      art/ (sprites, tiles, ui, fx) audio/ (sfx, music) fonts/
    data/        JSON game data: rarities, weapons, enemies, zones
    tools/       Python asset generators (sprites, sfx) - re-runnable, deterministic
    android/     export presets, keystore (git-ignored)
    build/       APK output (git-ignored)
    docs/        design, art direction, roadmap

## Toolchain (user-space, no root)

    godot        -> ~/.local/bin/godot        (Godot 4.8 stable)
    java/jdk17   -> ~/.local/opt/jdk17/bin/java
    sdkmanager   -> ~/Android/Sdk/cmdline-tools/latest/bin/sdkmanager
    adb          -> ~/Android/Sdk/platform-tools/adb   (~/.local/bin/adb)
    emulator     -> ~/Android/Sdk/emulator/emulator     (AVD: rustbound, x86_64 API 36)
    scrcpy       -> ~/.local/bin/scrcpy                (static 5.2, live mirror window)
    templates    -> ~/.local/share/godot/export_templates/4.8.stable/
    debug key    -> ~/.local/share/godot/keystores/debug.keystore (alias androiddebugkey)

SDK packages: platform-tools, platforms;android-36, build-tools;36.1.0,
emulator, system-images;android-36;google_apis;x86_64.

## Build

    ./tools/build.sh check       headless import + boot (catches script errors)
    ./tools/build.sh smoke       headless gameplay test: start run, sticks, kill,
                                 death/respawn, pause, teardown, desktop input
    ./tools/build.sh apk         debug APK -> build/rustbound-debug.apk (arm64 + x86_64)
    ./tools/build.sh emulator    boot the headless AVD and wait for it (~50 s)
    ./tools/build.sh deploy      apk + install + launch on emulator/device
    ./tools/build.sh shot NAME   screenshot -> build/shots/NAME.png
    ./tools/build.sh view        live mirror window of the emulator (scrcpy)
    ./tools/build.sh art         regenerate procedural art (Python + Pillow)
    ./tools/build.sh run         desktop window

Iteration loop while working: `check` -> `deploy` -> `shot`. The emulator is
currently left running headless; stop it with `adb emu kill`.

Emulator notes: headless means no GL display, so `-gpu host` fails; it runs
SwiftShader software GL, which caps a trivial scene at ~28 fps at 720x1600@320
(17 fps at 1080x2400). Use `./tools/build.sh run` on the desktop for true 60 fps
feel-testing; the emulator is for touch input, layout and Android integration.

## Controls

    Touch    left half: move stick; right half: aim stick (fires while held)
             DASH / RLD buttons bottom-centre, pause top-right
    Desktop  WASD move, mouse aim, LMB fire, R reload, Space dash, E interact, Esc pause
    Dev      add `--touch` user arg to force the touch UI with the mouse on desktop

## Status: M2-M4 core loop

Title -> zone brief -> arena waves -> AREA CLEAR -> intermission (NEXT AREA /
VENDOR / PACK / SKILLS) -> boss arena -> ZONE CLEARED -> next zone -> title.
3 zones x 3 arenas, procedural weapons (5 types, 5 makers, 6 rarities, mods,
elements), drops + magnet pickups, 2 equipped + 12 pack with equip/sell,
vendor restock each intermission, XP + levels + 12-node skill tree, WARDEN
boss with its own HP bar, JSON save on zone clear / quit.

Touch: left stick move, right stick aim+fire, SWAP / DASH / RLD buttons,
PAUSE (top right) for PACK / SKILLS / VENDOR / quit.
Desktop: WASD + mouse, R reload, Space dash, Q swap, Esc pause.
Dev: add `--touch` user arg to drive the touch UI with a mouse.

Not yet: multiple enemy types (raider + warden only), classes/action skills,
hub with contract board, music, element mechanics (colour only).

## Scripts

    scripts/core/     events (signal bus), game (profile/inventory/skills/shop), audio, main (flow)
    scripts/actors/   player, enemy (raider + warden)
    scripts/combat/   bullet (raycast tracer, crit, splash), loot_pickup
    scripts/world/    arena (zones, layouts, waves, loot), camera_rig, wall_block
    scripts/ui/       hud, touch_controls, menu_ui (PACK / SKILLS / VENDOR)
    scripts/loot/     weapon_gen (class_name WeaponGen)
    data/             weapons.json, rarities.json, enemies.json, skills.json, zones.json
