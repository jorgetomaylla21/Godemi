# The GoDemi Project

A top-down survival-thriller shooter built in **Godot 4.8** (Forward Plus). You wake up alone in the center of a walled circular city-island with no memory. Fight outward through increasingly dangerous districts, explore multi-floor buildings, decide who to trust, uncover a run-down underground lab revealing you were an experiment, and break off the island across one of three branching endings.

---

## Controls

| Action | Input |
| :--- | :--- |
| Move | `W` `A` `S` `D` |
| Aim / Shoot | Mouse / Left Click (hold for SMG) |
| Switch Weapons | `1`–`5` or Mouse Wheel |
| Reload | `R` |
| Dash / Dodge Roll | `Space` or `Shift` |
| Interact (Stairs, Generators, Logs, Hatch, Extraction) | `E` |
| Dialogue Advance / Skip | `Space`, `Enter`, `E`, or Left Click |
| Dialogue & Level-Up Choices | `1`–`3` or Click |
| Restart / Play Again | `R` (on Game Over / Ending screen) |

---

## Features

### Combat & Movement
- **Player Controller:** Aim toward cursor with distinct weapon barrel silhouettes, muzzle flash, recoil kickback, smoothed `Camera2D` with mouse look-ahead, and decaying screen shake.
- **Dash Ability:** Fast dodge-roll on `Space` / `Shift` with brief invulnerability frames, temporary enemy pass-through collision, cooldown bar, and fading cyan ghost trail.
- **Health & Survival Loop:** Player HP (`100` base) with invulnerability blink frames, enemy contact bump/knockback separation, Game Over overlay, and one-key restart.
- **Custom Crosshair:** Dynamic outlined reticle that expands slightly on each shot and hides cleanly during cutscenes and menus.
- **Procedural Audio (`Sfx` autoload):** Zero external audio files — runtime-generated `AudioStreamWAV` effects for shooting, hits, enemy pops, explosions, player hurt, reload, pickups, dash, XP blips, footsteps, and per-speaker dialogue voice blips.

### Arsenal (`WeaponData` Custom Resources)
All 5 weapons live as editable `.tres` files in `resources/weapons/`:

| Slot | Weapon | Highlights |
| :--- | :--- | :--- |
| `1` | **Pistol** | Balanced semi-auto starter (`12` mag, `1` dmg) |
| `2` | **Shotgun** | `6` pellets, wide spread, heavy knockback (`6` mag) |
| `3` | **SMG** | Hold-to-fire full-auto (`30` mag) |
| `4` | **Sniper** | High-speed piercing bolt (`4` dmg, pierces `3` enemies, `5` mag) |
| `5` | **Launcher** | Explosive `120` px AoE grenade with falloff & shockwave (`4` mag) |

### Supply Crates & Progression
- **Crate Drops & Landmarks:** Enemies (`14%` base chance) and island supply pads drop **Health** (`+25 HP`), **Ammo** (instant refill for all weapons), and **Overcharge** (`8s` infinite ammo + `1.5×` fire rate).
- **XP Gems & Level-Ups:** Every enemy drops magnetized XP gems. Leveling up pauses play and offers 3 random upgrade cards:
  - **Rapid Fire** (`+18%` Fire Rate)
  - **Heavy Rounds** (`+1` Bullet Damage)
  - **Swift Boots** (`+12%` Move Speed)
  - **Vitality** (`+25` Max HP & Heal)
  - **Sleight of Hand** (`-20%` Reload Time & `-18%` Dash Cooldown)
  - **Magnet Field** (`+60` XP Magnet Range)

### Enemies & Bosses
Each enemy has a distinct silhouette, color, hitbox, health bar (shown when damaged), white hit flash, knockback, floating damage numbers, and `CPUParticles2D` death burst:

- **Chaser** (red circle) — steady baseline pursuer
- **Sprinter** (yellow triangle) — fast pursuer that telegraphs and burst-dashes
- **Tank** (purple hexagon) — slow, high HP, knockback-resistant brute
- **Shooter** (orange diamond) — kites at medium range, checks line-of-sight before firing, and shoots swept-raycasted projectiles that cannot shoot or tunnel through walls
- **Splitter** (green circle) — splits into 2 fast **Mini Chasers** on death
- **Lab Security Guardian** (mini-boss) — armored crimson-violet octagon with telegraphed 3-shot spreads guarding the Master Key in the Underground Lab
- **Wall Warden** (finale boss) — heavy 8-sided boss with 5-shot spread volleys and a Phase 2 10-shot radial nova below `50%` HP

### Circular Walled City-Island
- **Seamless Chunk Streaming:** `768×768` deterministic `Vector2i` chunks using `48×48` linear-filtered `ImageTexture` terrain with smooth `FastNoiseLite` edge blending and zero visible chunk seams.
- **Concentric Urban Zones (`r = 3000 px`):**
  - **Center Plaza** (`Low Threat`) — starting monument, safe spawn ring, clear avenues
  - **Mid-City** (`Moderate`) — ring roads, cardinal avenues with dashed lines, urban cover props, story buildings
  - **Outer Ring** (`High Threat`) — tougher enemy compositions & HP scaling (`1.0×` → `1.25×` → `1.6×`)
  - **Perimeter Wall & Ocean** — watertight 64-segment concrete wall surrounding the island with deep ocean beyond
- **Circular Radar Minimap:** Shows concentric zones, avenues, wall, live player position/facing, labeled enterable buildings (`R`, `K`, `M`), extraction landmarks (East Dock, North Helipad, West Gate), and switches to a **Lab Radar** while underground.

### Multi-Floor Enterable Buildings
- **Roof Cutaway on Entry:** Crossing a doorway smoothly fades the exterior roof out to reveal the top-down interior, and fades it back in on exit.
- **Stairwell Floor Swapping (`[E]`):** Active floor visibility, `StaticBody2D` colliders, and `Area2D` monitoring swap cleanly per floor; non-ground floors seal the ground doorway and basements dim the surroundings.
- **4 Island Buildings:**
  - **Corner Block** (NE, South door) — `Floor 1 ↔ Floor 2 ↔ Rooftop`
  - **Kestrel's Apt** (NW, East door, minimap **`K`**) — `Floor 1 ↔ Floor 2 ↔ Floor 3` (Kestrel NPC & meeting cutscene)
  - **Relay Office** (SE, North door, minimap **`R`**) — `Basement ↔ Floor 1 ↔ Floor 2` (glowing terminal & Mira radio call)
  - **Maint. Annex** (SW, North door, minimap **`M`**) — `Sub-Basement ↔ Basement ↔ Floor 1 ↔ Floor 2` (hatch leading to the Underground Lab)

### Story, Underground Lab & 3 Branching Endings
- **In-Engine Cutscene & Dialogue System (`dialogue_ui.gd`):** Letterbox bars, black-screen fades, paused-safe `Camera2D` pans/resets, portrait slots, typewriter text with synth voice blips, fast-skip, and branching choices.
- **Trust & Flag Tracking (`StoryState` autoload):** Persistent trust scores for **Mira**, **Kestrel**, and **Dr. Vance**, plus story flags and a live top-center `OBJECTIVE` bar.
- **Underground Lab (Zone 4):** Enclosed flickering facility beneath the city featuring shattered **Pod 04 `[EMPTY]`**, 2 readable environmental logs, 2 backup generators, **Dr. Vance** and the **Experiment Reveal** cutscene, a 3-way alliance choice, the **Lab Security Guardian** lockdown fight, and the **Master Wall Clearance Key**.
- **Surface Alert & Branching Finales:** Returning from the lab applies an alliance-specific surface alert tint, lights the active extraction beacon, spawns the **Wall Warden**, and plays one of 3 animated endings with a summary screen:
  - **Ending A — Clean Extraction (`Mira`):** Small boat departs from the **East Seawall Dock**
  - **Ending B — Burn It Down (`Kestrel & Dr. Vance`):** Helicopter lands and lifts off from the **North Helipad**
  - **Ending C — Lone Survivor (`Lone Wolf`):** Heavy blast doors blow open at the **West Main Perimeter Gate**

---

## Project Structure

```text
top-down-shooter/
├── project.godot              # Engine config, input map, physics layers, autoloads (Sfx, StoryState)
├── plan.md                    # Full Phase 1 & Phase 2 development roadmap (Steps 1–11)
├── story.md                   # Complete narrative & cutscene/player-action breakdown
├── vision.txt                 # Original story concept notes
├── resources/weapons/         # WeaponData .tres files (pistol, shotgun, smg, sniper, launcher)
├── scenes/
│   ├── game.tscn              # Main scene (World, UndergroundLab, Player, Enemies, HUD, Overlays)
│   ├── player.tscn            # Player rig (Gun, Body, Muzzle/Flash, Hurtbox, Camera2D)
│   ├── Enemy.tscn             # Reusable enemy scene with floating HealthBar
│   └── bullet.tscn            # Player Area2D projectile scene
└── scripts/
    ├── game.gd                # Main game loop, wave/zone spawning, XP/upgrades, story beats, endings
    ├── player.gd              # Movement, aiming, weapons, reload, dash, camera shake/look-ahead
    ├── weapon_data.gd         # Custom Resource schema for weapons
    ├── bullet.gd              # Piercing, scaling, and AoE explosion projectile logic
    ├── Enemy.gd               # 5 archetypes + Mini Chaser + Lab Guardian + Wall Warden + LOS AI
    ├── enemy_bullet.gd        # Enemy projectile with swept wall collision checks
    ├── pickup_crate.gd        # Health, Ammo, and Overcharge supply crates
    ├── xp_gem.gd              # Magnetized XP gems
    ├── world_generator.gd     # Circular island, roads, perimeter wall, landmarks, buildings, endings
    ├── world_chunk.gd         # Seamless blended ground texture chunks & urban cover props
    ├── building.gd            # Roof-fade cutaway & stairwell floor-layer swapping system
    ├── underground_lab.gd     # Zone 4 run-down lab, pods, logs, generators, Dr. Vance reveal
    ├── dialogue_ui.gd         # Letterbox cutscenes, camera pans, typewriter dialogue & choices
    ├── story_state.gd         # Persistent trust, flags, seen beats, and objective autoload
    ├── minimap.gd             # Circular island radar & rectangular lab radar
    ├── crosshair.gd           # Dynamic custom aiming reticle
    └── sfx.gd                 # Procedural AudioStreamWAV sound engine autoload
```

---

## How to Run

1. Open the project folder in **Godot 4.8+**.
2. Press **F5** (Play Project) — the main scene is set to `scenes/game.tscn`.

---

## Docs
- [plan.md](plan.md) — Complete milestone history (Phase 1 Steps 1–6 & Phase 2 Steps 7–11)
- [story.md](story.md) — Full story beats, characters, multi-floor spec, and locked decisions
- [vision.txt](vision.txt) — Original concept note
