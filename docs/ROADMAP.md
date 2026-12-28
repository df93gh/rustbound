# RUSTBOUND - Roadmap

Milestones are shippable states, not dates. Each ends with something runnable
on the phone or in the desktop window.

## M0 - Toolchain and skeleton (now)

- [x] User-space Godot 4.8, JDK 17, Android SDK cmdline-tools
- [x] Export templates installed, debug keystore generated
- [x] Project boots headless, exports a debug APK
- [x] Folder structure, autoload stubs, input map
- [x] Procedural art toolchain (inking helpers + generated app icon)
- [x] Headless Android 36 emulator (AVD `rustbound`), APK installed and booted on it

## M1 - Vertical slice (one arena, one fight)

Verified on the Android emulator (touch) and by `tools/smoke_test.gd` (headless).

- [x] Title screen -> play -> death -> respawn loop
- [x] Player: twin-stick move/aim, fire, reload, dash, HP, hit flash
- [x] One enemy type (raider, ranged) with chase/strafe/shoot AI
- [x] Arena walls, camera follow + shake, damage numbers
- [x] Touch sticks + desktop controls both working
- [x] Exported APK installed and played on the Android 36 emulator
- [ ] 60 fps on device: emulator is SwiftShader software GL (~25-30 fps);
      needs a check on real hardware (run `./tools/build.sh run` on desktop for 60 fps)

M1 notes / gotchas found while building it:
- UI must live in a CanvasLayer: anything in canvas layer 0 is dragged around
  by the Camera2D (HUD and touch sticks ended up off-screen).
- Custom canvas ShaderMaterial sprites did not render on the emulator's
  SwiftShader (sprite + no material drew fine) -> hit flash is a baked white
  silhouette sprite overlay, no shader.
- Title/HUD/touch are children of a UI CanvasLayer under Main; world, HUD and
  touch are PROCESS_MODE_PAUSABLE so the pause overlay can use the real tree pause.

## M2 - Loot and weapons

- [ ] Weapon data model + procedural generator (type x maker x rarity x mods)
- [ ] 5 weapon types, 5 makers, 6 rarity tiers, elements
- [ ] Drop rolls from enemy loot tables, pickups, equip/compare
- [ ] Loot cards + rarity frames + vending-machine sell

## M3 - Zone run

- [ ] 3-5 arena chain, wave spawner, room locks, forward gate
- [ ] 3 more enemy types + boss with phases
- [ ] Chests, Vault Gate bonus roll, extraction

## M4 - RPG layer

- [ ] XP, levels, skill points, 3 tracks
- [ ] 3 playable classes with action skills
- [ ] Hub: vending machine, contract board, stash
- [ ] Save/load JSON (user://save.json)
- [ ] Audio pass: SFX + 1 adaptive music loop

## M5 - Ship

- [ ] Balance pass, difficulty curve, loot rate tuning
- [ ] Performance pass on low-end (draw calls, particle budget)
- [ ] Icon, splash, store listing text, privacy note (no data collected)
- [ ] Release APK signed with a project keystore
