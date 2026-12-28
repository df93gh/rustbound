# RUSTBOUND - Game Design Document

## Pitch

Planet Kestrel-9 is a cracked desert moon that Helix Extraction gutted for ore and
left for dead. You are a Ruster: a scavenger with a gun, a debt, and a bad attitude.
Descend into the Scar, shoot your way through raiders, mutants and Helix's
abandoned security, and crack the buried Vault Gates before somebody else does.

Top-down twin-stick looter-shooter with an RPG layer. Sessions of 5-15 minutes,
played in landscape on a phone.

## Pillars

1. **Guns are the story.** Every weapon is procedurally assembled and named; a
   green SMG from a trash pile should still feel like a character.
2. **Readable chaos.** Thick inked outlines, flat cel shading, high-contrast
   rarity colors. Bullets, enemies and loot read at arm's length on a phone.
3. **Power fantasy with a cost.** Big numbers, screen shake, explosions; ammo is
   shared by type and Scrap is always short.
4. **Short loops, deep hooks.** Zone runs of 5-15 min; builds and loot make you
   come back.

## Tone and voice

Pulp sci-fi, gallows humor, 2-3 word item names with a parenthetical flavor line
("Bastion (Trademark Pending)"). Vending machines talk too much. Nobody is
sincere about anything except money.

## Core loop

    Hub (Cindercliff) -> pick a zone contract -> zone run (3-5 arenas)
      -> kill / loot / level -> zone boss -> Vault Gate
      -> extract with Scrap + gear -> spend Scrap at vending machines -> repeat

A zone run is a chain of 3-5 arena rooms. Each room locks until its wave is
cleared, then offers a loot chest and a forward gate. The last room holds a boss
and a Vault Gate with a guaranteed Epic-or-better drop.

## Combat

- Twin-stick: left stick moves, right stick aims and fires automatically.
- Dash: short i-frame slide on a cooldown (0.8 s), the main defensive verb.
- Reload: manual R / button; reload time scales with weapon.
- Elements: Kinetic, Incendiary (burn DoT), Shock (chain + stun), Corrosive
  (melts armor), Cryo (slow). Enemy health bars show shield (blue) and armor
  (yellow) layers that elements answer.
- Crits: random and weak-point based, 2x damage, yellow damage numbers.
- Dying is cheap but not free: respawn at room start with 10% Scrap loss.

### Weapon makers

| Maker   | Quirk                                              |
|---------|----------------------------------------------------|
| Kestrel | Baseline. Nothing to complain about.                |
| Bulwark | Heavy, slow, huge per-shot damage, small mags.     |
| Zephyr  | Fast, spraying, inaccurate.                        |
| Torvold | Explosive: area damage, self-knockback risk.       |
| Vesper  | Energy: no ammo, overheats on sustained fire.      |

### Weapon types

Pistol, SMG, Shotgun, Assault Rifle, Launcher. Each has base stats; maker,
rarity and modifiers roll on top.

### Rarity tiers

| Tier       | Color  | Modifiers | Drop weight |
|------------|--------|-----------|-------------|
| Common     | white  | 0-1       | 55          |
| Uncommon   | green  | 1-2       | 26          |
| Rare       | blue   | 2-3       | 12          |
| Epic       | purple | 3-4       | 5           |
| Legendary  | orange | 4-5 + unique mod | 1.8 |
| Anomalous  | cyan   | 5 + redacted rule | 0.2 |

## RPG systems

- **Levels**: XP from kills and contracts; +max HP and small damage bumps.
- **Skill points**: one per level, spent on three tracks (Guns, Grit, Gritter).
- **Scrap**: currency from kills, chests and selling. Vending machines sell
  ammo, meds and 3 rotating guns per visit.
- **Inventory**: 2 equipped weapons (swap on the fly) + 12 backpack slots.
  Sell from the menu; compare cards side by side.
- **Classes** (pick one at start, action skill on cooldown):
  - **Drifter**: deploys a sentry turret (Rook).
  - **Echo**: phase-dash through enemies; brief stealth after.
  - **Bulwark**: dome shield that eats projectiles.

## World

Hub: Cindercliff (vending machine, quest board, stash).
Zones (v1): The Dustpan (tutorial), Scrapworks (raider factory), Vaultgate
Ruins (endgame). Each zone is an arena chain with its own tileset, enemy mix
and boss.

## MVP scope (v0.1)

1. One hub room + one zone of 3 arenas + 1 boss.
2. Player: move, aim, fire, reload, dash, 2 weapon slots, HP, death/respawn.
3. Enemies: 2 ranged raiders, 1 melee skitter, 1 shielded sentry, 1 boss.
4. Procedural weapons (type x maker x rarity x modifiers), drops + pickup.
5. Loot cards, damage numbers, hit flash, screen shake.
6. Save: level, Scrap, inventory (JSON, user://save.json).
7. Android export: touch sticks, pause, landscape, 60 fps on mid devices.

## Out of scope for v0.1

Multiplayer, procedural zones (arena prefabs only), quests beyond contracts,
story cutscenes, cloud saves, in-app purchases.

## Controls

| Action  | Touch                     | Desktop            |
|---------|---------------------------|--------------------|
| Move    | left virtual stick        | WASD / arrows      |
| Aim     | right virtual stick (fires)| mouse              |
| Fire    | right stick active        | LMB                |
| Reload  | reload button             | R                  |
| Dash    | dash button               | Space              |
| Swap    | weapon button             | Q / wheel          |
| Pause   | pause button              | Esc                |
| Interact| contextual button         | E                  |


## Content tables (v0.4.0-m4)

Enemies (data/enemies.json):

| kind      | role                          | hp   | notes                                              |
|-----------|-------------------------------|------|----------------------------------------------------|
| raider    | ranged skirmisher             | 40   | 2-round bursts, strafes at ~230 px                  |
| skitter   | melee rusher                  | 22   | bites every 0.75 s, very fast                       |
| stinger   | fast ranged skimmer           | 26   | single quick shots, strafes at ~210 px              |
| sentry    | stationary burst turret       | 55   | never moves, no knockback, 3-round bursts           |
| brute     | melee slammer                 | 160  | slow, 20 dmg bite every 1.5 s, reach 64             |
| warden    | boss (zones 1-3)              | 460  | 5-pellet fan aimed at the player                    |
| foreman   | boss (zone 4, THE FOREMAN)    | 950  | 12-bullet radial ring every 2.4 s + slow chase      |
| matriarch | boss (zone 5, THE MATRIARCH)  | 1400 | melee bites, 14-bullet ring, summons 2 skitters / 7.5 s |

Zones (data/zones.json), linear: 3 arenas (zones 1-3) or 4 arenas (zones 4-5),
last arena holds the boss. Zone level drives loot/hp scaling.

| # | id        | name             | lvl | mix                                  | boss        |
|---|-----------|------------------|-----|--------------------------------------|-------------|
| 1 | dustpan   | THE DUSTPAN      | 1   | raider                               | WARDEN      |
| 2 | scrapworks| SCRAPWORKS       | 4   | raider, skitter, stinger             | WARDEN      |
| 3 | vaultgate | VAULTGATE RUINS  | 8   | raider, skitter, sentry              | WARDEN      |
| 4 | foundry   | THE FOUNDRY      | 11  | raider, sentry, stinger, brute       | THE FOREMAN |
| 5 | hive      | THE DEEP HIVE    | 14  | skitter, stinger, brute, raider      | THE MATRIARCH |
