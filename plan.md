# The GoDemi Project — Development Roadmap

> Story & design spec: [story.md](story.md) · Original concept: [vision.txt](vision.txt)

---

## Phase 1 — Combat & Prototype Foundations ✅

### Step 1 — Combat Foundations & Visual Readability ✅ (completed)
- [x] Configure named 2D physics collision layers (`world`, `player`, `enemy`, `player_bullet`, `enemy_bullet`) in `project.godot`
- [x] Dark background contrast, `Area2D` bullets with hit detection & off-screen cleanup
- [x] `Enemy` hitbox synced to `20.0` radius, `_physics_process` movement, health & death
- [x] Colored `Player` with `Gun` barrel, `Muzzle` spawn point, and smoothed `Camera2D`

### Step 2 — Health, Damage, Spawner & Game Loop ✅ (completed)
- [x] Player HP, hurtbox contact damage, i-frames blink feedback
- [x] HUD health bar, score, timer, floating enemy HP bars
- [x] Scaling off-screen enemy spawner and Game Over / Restart (`R`) overlay

### Step 3 — Game Feel & Polish ("Juice") ✅ (completed)
- [x] Hit flash, knockback, floating damage numbers, death bursts
- [x] Muzzle flash, gun recoil, screen shake, camera look-ahead
- [x] Procedural `Sfx` autoload and custom outlined crosshair

### Step 4 — Weapon Variety & Movement Ability ✅ (completed)
- [x] `WeaponData` resource with Pistol, Shotgun, SMG, Sniper, and Launcher `.tres` files
- [x] Weapon switching (`1–5` / scroll wheel), ammo/reload (`R`), supply crates, and Dash (`Space`/`Shift`)

### Step 5 — Procedural Chunk World Foundation ✅ (completed)
- [x] Deterministic `Vector2i` chunk streaming with seamless `FastNoiseLite` blending
- [x] Cover obstacles, landmark pads with persistent crates, and obstacle-safe spawning

### Step 6 — Enemy Variety & Progression ✅ (completed)
- [x] Chaser, Sprinter, Tank, Shooter (with telegraphed `enemy_bullet`), Splitter (+ Mini Chasers)
- [x] Wave scaling, magnetized XP gems, XP bar, and Level-Up upgrade cards (`1–3`)

---

## Phase 2 — The GoDemi Project (Circular Island & Story)

### Step 7 — Circular Walled City-Island Foundation ✅ (completed)
- [x] Rename project to **The GoDemi Project** in `project.godot`
- [x] Re-center world on `(0, 0)` with a circular walled island (`r = 3000 px`) surrounded by ocean
- [x] Concentric urban zones (**Center Plaza**, **Mid-City**, **Outer Ring**) with smooth blended ground textures, ring roads, and cardinal avenues
- [x] Solid circular concrete perimeter wall with 3 visible extraction landmarks:
  - East: **Seawall Boat Dock** (Ending A)
  - North: **Wall Tower Helipad** (Ending B)
  - West: **Main Perimeter Gate** (Ending C)
- [x] Circular radar minimap showing zones, roads, wall, landmarks, and player position/aim
- [x] Distance-from-center enemy difficulty scaling (zone-based archetype weights + HP scaling) and wall-bounded spawning

### Step 8 — Multi-Floor Enterable Buildings ✅ (completed)
- [x] Reusable `Building` system matching the locked spec: fade roof out on entry + stairwell trigger swapping active floor layers (`Sub-Basement ↔ Basement ↔ Floor 1 ↔ Floor 2 ↔ Rooftop`)
- [x] Floor-isolated visibility and collision masks so inactive floors don't render or block movement/bullets
- [x] Place initial enterable buildings in **Center Plaza** & **Mid-City** (including the first tutorial building and Kestrel's apartment block)

### Step 9 — Cutscene, Dialogue & Trust System ✅ (completed)
- [x] Reusable in-engine cutscene manager (`Camera2D` pans, letterbox bars, input lock)
- [x] Dialogue box UI with speaker name, portrait slot, synth voice blips, and choice buttons (`1–3`)
- [x] Persistent trust flags for **Mira**, **Kestrel**, and **Dr. Vance**
- [x] Wire Prologue awakening, Mira radio call, Kestrel meeting, and Outer Wall lockdown scan

### Step 10 — Underground Run-Down Lab (Zone 4) ✅ (completed)
- [x] Basement → Sub-Basement descent transition into the dark, flickering **Underground Lab**
- [x] Broken containment pods, environmental story logs, backup generator/terminal objective
- [x] **Experiment Reveal** cutscene & Act III major alliance choice
- [x] Lab Security Lockdown mini-boss wave + **Master Wall Clearance Key**

### Step 11 — Finale, Wall Warden Boss & 3 Branching Endings ✅ (completed)
- [x] Surface alert state reflecting Act III decision
- [x] **Wall Warden** finale encounter and branch-specific extraction routes:
  - **Ending A (Mira):** Small boat extraction from the East Seawall Dock
  - **Ending B (Kestrel / Vance):** Helicopter extraction from the North Wall Tower Helipad
  - **Ending C (Lone Wolf):** Breaking down the West Main Perimeter Gate
- [x] Ending cutscenes, credits/summary screen, and replay option
