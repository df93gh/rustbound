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
    adb          -> ~/Android/Sdk/platform-tools/adb

## Build

    ./tools/build.sh check     headless import + script check
    ./tools/build.sh apk       exported debug APK -> build/rustbound-debug.apk
    ./tools/build.sh art       regenerate procedural sprite sheets (Python + Pillow)

## Controls

    Touch    left half: move stick, right half: aim stick (fires)
    Desktop  WASD move, mouse aim, LMB fire, R reload, Space dash, E interact, Esc pause
