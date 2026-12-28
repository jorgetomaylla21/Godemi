# Top-Down Shooter Polish Plan

This roadmap tracks the planned upgrades from the initial circle-prototype into a polished top-down shooter.

## Step 1 — Combat Foundations & Visual Readability ✅ (completed)
- [x] Configure named 2D physics collision layers (`world`, `player`, `enemy`, `player_bullet`, `enemy_bullet`) in `project.godot`
- [x] Set a dark background color so bright entities have strong contrast
- [x] Convert `Bullet` from `CharacterBody2D` to `Area2D` (no physical knock-pushing), increase speed, add damage, hit detection (`body_entered`), and off-screen cleanup (`VisibleOnScreenNotifier2D` + lifetime fallback)
- [x] Fix `Enemy` hitbox radius to match its `20.0` drawn radius, move movement into `_physics_process`, add health + `take_damage()` + death (`queue_free()`), and color it red
- [x] Color `Player` cyan, add a `Gun` polygon barrel so rotation is readable, add a `Muzzle` (`Marker2D`) spawn point, and attach a smoothed `Camera2D`
- [x] Remove the stray `Bullet` node from `game.tscn` and place a few spaced test enemies

## Step 2 — Health, Damage, Spawner & Game Loop ✅ (completed)
- [x] Add player HP, enemy contact damage, and brief invulnerability frames (i-frames) with blink feedback
- [x] Add a `CanvasLayer` HUD with a player health bar and score/survival timer
- [x] Add tiny floating health bars above damaged enemies (hidden when at full HP)
- [x] Add an enemy spawner that spawns enemies just outside the camera bounds on a scaling timer
- [x] Add a Game Over overlay with a quick Restart button (and hotkey)

## Step 3 — Game Feel & Polish ("Juice") ✅ (completed)
- [x] Hit flash (`modulate` white briefly) and subtle knockback impulse when enemies take damage
- [x] Floating damage numbers on hit
- [x] Brief screen shake on shots, hits, and explosions
- [x] Muzzle flash and enemy death burst particles (`GPUParticles2D` / `CPUParticles2D`)
- [x] Basic SFX (shoot, hit thud, enemy pop, player hurt, reload, pickup)
- [x] Custom crosshair cursor and subtle camera look-ahead toward the mouse

## Step 4 — Weapon Variety & Movement Ability ✅ (completed)
- [x] Create a `WeaponData` custom `Resource` (`damage`, `fire_rate`, `bullet_speed`, `pellets`, `spread`, `ammo`, `reload_time`, `automatic`)
- [x] Implement initial weapon set:
  - **Pistol** (balanced semi-auto starter)
  - **Shotgun** (multi-pellet spread + knockback)
  - **SMG / Assault Rifle** (hold left-click via `is_action_pressed` + fire cooldown)
  - **Sniper / Railgun** (high-speed piercing shot)
  - **Launcher / Grenade** (explosive AoE projectile)
- [x] Weapon switching (`1–5` / mouse wheel) and HUD indicator (weapon name + ammo/reload)
- [x] Add optional temporary weapon crate drops from enemies
- [x] Add a **Dash / Dodge roll** (`Space` or `Shift`) with cooldown and ghost trail

## Step 5 — Procedural / Infinite World Generation ✅ (completed)
- [x] Build a chunk-based world manager keyed by `Vector2i(chunk_x, chunk_y)` (e.g., `512×512` px chunks) loading a `3×3` grid around the player and freeing distant chunks
- [x] Seed each chunk deterministically from `world_seed` + chunk coordinates so backtracking is consistent
- [x] Render subtle ground grid/details (pebbles, tiles, patches) so player movement feels grounded
- [x] Add cover obstacles (rocks/pillars/walls on the `world` collision layer) to kite enemies around
- [x] Use `FastNoiseLite` for biome transitions (e.g., grass, ruins, desert, ice) and landmark props/loot crates

## Step 6 — Enemy Variety & Progression ✅ (completed)
- [x] Differentiate enemies with color + shape + behavior:
  - **Chaser** (red circle) — current baseline
  - **Sprinter** (yellow triangle) — fast, low HP, burst rush
  - **Tank** (purple hexagon/square) — slow, high HP, knockback resistant
  - **Shooter** (orange diamond) — maintains range, fires telegraphed `enemy_bullet` projectiles
  - **Splitter** (green circle) — splits into 2 smaller fast enemies on death
- [x] Scale enemy wave composition by survival time or biome
- [x] Optional: XP gems and upgrade cards on level-up / wave clear
