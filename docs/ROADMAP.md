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

- [x] Weapon data model + procedural generator (type x maker x rarity x mods)
- [x] 5 weapon types, 5 makers, 6 rarity tiers, elements
      (elements are name/colour only for now - no DoT/chain/cryo mechanics yet)
- [x] Drop rolls from enemies (boss always drops), rarity-coloured pickups with magnet
- [x] Equip / swap (2 slots + 12-slot pack), detail card, sell for scrap
- [x] Loot toast, rarity frames, vendor buys + sells, auto-sell when pack is full
- [ ] Side-by-side compare numbers on the card (card shows the item's own stats only)

## M3 - Zone run

- [x] Arena chain per zone, wave spawner, clear -> **walk through the exit gate** into the next arena
- [x] CINDERCLIFF town hub: trader + medic NPCs (interact / USE button), 3 zone doors
      on the right wall (unlock as zones are cleared), decorative props, walk-through travel
- [x] Skitter (fast melee rusher) mixed into zones 2-3; raider + warden sprites redrawn,
      dedicated 96px warden sprite
- [x] Player sprite redrawn to read as a person from above (face, hat, arms, hands on gun)
- [x] README screenshot gallery (docs/screenshots/)
- [x] 3 zones x 3 arenas with their own floor/wall tint, layouts, wave counts, story lines
- [x] Boss arena: WARDEN (1.9x raider, 5-pellet fan, own HP bar) on the last arena of each zone
- [x] Medkits: buy at the medic, use mid-fight (H / MED button), heal 50% max HP
- [x] Death penalty: lose 15% scrap and the current wave restarts from the top
- [x] Chests / Vault Gate bonus roll (boss drop covers this for now)
- [x] Sentry enemy (stationary burst turret, zone 3+)

## M4 - RPG layer

- [x] XP per kill, level curve, +HP per level, +1 skill point per level
- [x] 12-node skill tree in 3 tracks (Guns / Grit / Scrapper) with prereqs, all effects live
- [x] Skill / pack / vendor menu (one tabbed screen, opened from pause or intermission)
- [x] Save/load JSON (user://save.json) - saved on zone clear and quit
- [ ] 3 playable classes with action skills
- [x] Town hub with vendor + medic + zone doors (contract board + stash still skipped)
- [ ] Music (SFX pass done)

## M5 - Five zones, new enemies, HUD polish

- [x] Compact HUD: smaller top-left / top-right blocks, lighter scrims, thinner boss bar
- [x] Touch restyle: smaller semi-transparent sticks (68px ring) and buttons (34px),
      translucent USE button, compact pause button
- [x] New enemies: Sentry Turret (stationary 3-round burst), Stinger (fast ranged
      skimmer, single quick shots), Brute (slow 160 HP melee slammer, 20 dmg)
- [x] Enemy AI knobs in data: stationary, pattern ("ring" radial volley), ring count,
      melee_interval / melee_reach, summon (kind, count, interval), boss flag
- [x] Zones 4 and 5: THE FOUNDRY (lvl 11, 4 arenas, warm tint) and THE DEEP HIVE
      (lvl 14, 4 arenas, green tint); town wall now has 5 zone doors
- [x] Boss kinds: WARDEN (fan burst), THE FOREMAN (radial volleys + saw mech sprite),
      THE MATRIARCH (melee + radial volley + summons skitters, 128px queen sprite)
- [x] Player sprite polish (nose profile, mouth, bedroll, shoulder light, gun detail)
      and a subtle walk bob in code
- [x] Enemy mix per zone: stingers in zone 2, sentries in zone 3, brutes in zones 4-5

## M6 - Ship

- [ ] Balance pass, difficulty curve, loot rate tuning
- [ ] Performance pass on low-end (draw calls, particle budget)
- [ ] Icon, splash, store listing text, privacy note (no data collected)
- [ ] Release APK signed with a project keystore
