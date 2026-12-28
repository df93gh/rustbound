# RUSTBOUND

Top-down 2D looter-shooter RPG for Android. Cel-shaded, inked-outline art
direction in the spirit of Borderlands. Built with Godot 4.8 (GDScript,
gl_compatibility renderer).

Design docs live in `docs/`. Start with `docs/GAME_DESIGN.md`.

## Screenshots

| | |
|---|---|
| ![Cindercliff town hub](docs/screenshots/02-cindercliff.png) **Cindercliff** - the town hub: trader, medic, and the zone doors that unlock as you clear zones | ![Arena combat](docs/screenshots/06-arena-combat.png) **The Dustpan** - raiders, tracers and scrap mid-fight |
| ![Trader prompt](docs/screenshots/03-npc-prompt.png) **Trader** - walk up, tap USE (or press E) to open the shop | ![Vendor menu](docs/screenshots/04-vendor.png) **Vendor** - procedural guns across 6 rarities |
| ![Medic menu](docs/screenshots/05-medic.png) **Medic** - buy medkits; they heal 50% max HP mid-fight | ![Skitter wave](docs/screenshots/07-skitter-wave.png) **Skitters** - fast melee rushers in zones 2-3 |
| ![WARDEN boss](docs/screenshots/08-warden.png) **WARDEN** - zone boss with a minigun fan attack | ![Title screen](docs/screenshots/01-title.png) **Title** - profile, controls hint, version |

All shots are 1600x720 captures from the Android build running in the emulator
(`docs/screenshots/`, downscaled to 1280x576).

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
             SWAP / DASH / RLD / MED buttons bottom-centre, USE appears near NPCs,
             pause top-right (PACK / SKILLS / VENDOR / MEDIC / quit)
    Desktop  WASD move, mouse aim, LMB fire, R reload, Space dash, Q swap, H medkit,
             E interact, Esc pause
    Dev      add `--touch` user arg to force the touch UI with the mouse on desktop

## Status: town hub + linear zone route (v0.3.1-m3)

Title -> CINDERCLIFF (trader, medic, three zone doors) -> walk into a door ->
arena waves -> AREA CLEAR opens the east gate -> walk through it -> next arena
-> WARDEN boss -> back to town (zone banked, next door unlocked).
Loot drops magnet in; 2 equipped slots + 12-slot pack; vendor + medic in town
(also in the pause menu); 12-node skill tree; medkits; death costs 15% scrap
and restarts the wave; JSON save on zone clear / quit.

Enemies: raider (ranged), skitter (melee rusher, zones 2-3), WARDEN (boss).
Art: 48px actors with 3px ink, player drawn as a readable person from above
(face with brow and eyes, bone-brim hat pushed back, sleeved arms and hands on
the gun, shoulders, backpack), dedicated 96px warden, 64px props (crates,
barrels, rocks, bones, signs), vendor + medic stations, tinted zones, wall
drop shadows, tiled sand floor.

Not yet: element mechanics (colour only), sentry enemy, chests, classes/action
skills, contract board/stash, music, side-by-side weapon compare.

## Scripts

    scripts/core/     events (signal bus), game (profile/inventory/skills/shop), audio, main (flow)
    scripts/actors/   player, enemy (raider, skitter, warden)
    scripts/combat/   bullet (raycast tracer, crit, splash), loot_pickup
    scripts/world/    arena (town hub, zones, layouts, waves, gates, loot), camera_rig, wall_block
    scripts/ui/       hud, touch_controls, menu_ui (PACK / SKILLS / VENDOR / MEDIC)
    scripts/loot/     weapon_gen (class_name WeaponGen)
    data/             weapons.json, rarities.json, enemies.json, skills.json, zones.json
