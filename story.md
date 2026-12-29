# The GoDemi Project — Story & Gameplay Flow

> **Title:** The GoDemi Project  
> **Tone:** Survival thriller with a bit of mystery  
> **Premise** (from [vision.txt](vision.txt)): A circular, walled city-island cut off from the mainland. You wake up alone with no memory, explore outward through increasingly dangerous districts and multi-floor buildings, meet characters you may or may not trust, uncover a run-down underground lab revealing you were an experiment, and ultimately fight your way off the island.

---

## World Layout (Concentric Circular Island)

| Zone | Location | Difficulty | Key Features |
| :--- | :--- | :--- | :--- |
| **Zone 1: The Center Plaza** | Center of the island | Low | Where you wake up; quiet streets, starter gear, tutorial sightlines |
| **Zone 2: Mid-City Districts** | Inner-to-mid ring | Medium | Enterable multi-floor buildings (roof fades out on entry; stairwell triggers swap floor layers), NPC hideouts, loot, tougher enemy patrols |
| **Zone 3: The Outer Ring** | Near the perimeter walls | High | Heavily guarded checkpoints, elite enemies (Tanks, Shooters, Sprinters), locked escape routes |
| **The Perimeter Wall** | Edge of the circle | Boss / Finale | Massive concrete wall isolating the island from the mainland; houses the outer **Boat Dock** (Ending A), **Wall Tower Helipad** (Ending B), and **Main Wall Gate** (Ending C) |
| **Zone 4: Underground Lab** | Beneath the city | High | Run-down, flickering bio/security facility accessed through building basements; reveals your origin |

*Design rule: Distance from the center drives enemy toughness, loot quality, and story escalation. You can technically push outward early, but the outer ring warns you through visual tension and stronger enemies.*

---

## Key Characters

Choices to **Trust**, **Question**, or **Refuse** these characters shift who helps you, which lab/building paths open, and how the escape ends.

- **Mira — The Radio Voice (Helpful Guide?)** — Contacts you on a scavenged street terminal. Claims she's trapped in a mid-city high-rise and wants to escape together. *(May actually be a former lab handler monitoring your progress.)*
- **Kestrel — The Scavenger (Street Survivor)** — Lives on the upper floor of an apartment block. Knows where the outer wall patrols rotate and sells/trades keycards, but warns you not to trust anyone on the radio.
- **Dr. Vance — The Janitor (Hidden Witness)** — Hiding in the basement/maintenance level leading to the underground lab. Remembers the experiments and gives you the choice to destroy the lab data, expose it to the mainland, or take an experimental upgrade.

---

## Multi-Floor Building Mechanic (Locked Spec)

- **Roof Cutaway on Entry:** Crossing a building doorway smoothly fades the exterior roof layer out to reveal the top-down interior floor; stepping back outside fades the roof back in.
- **Stairwell Floor Swapping:** Stepping onto a stairwell trigger inside a building swaps the active floor layer up or down (e.g., `Sub-Basement ↔ Basement ↔ Floor 1 ↔ Floor 2 ↔ Rooftop`), hiding inactive floors and updating collision masks to match the current floor.

---

## Story Breakdown: Cutscenes & Player Actions

### Prologue — Waking Up Alone

1. **[CUTSCENE — Opening Awakening]**
   - Black screen with muffled distant ocean waves and a faint hum behind concrete walls.
   - Fade in on the **Center Plaza**: the player lies still in an empty, overgrown city square. Far in the background, towering perimeter walls ring the horizon.
   - Player sits up, looks at their hands and surroundings, disoriented. No UI clutter — just the quiet city breeze.

2. **[PLAYER ACTION — First Steps & Orientation]**
   - Full control returns immediately in the quiet center.
   - Explore the plaza, find a discarded **starter pistol** and a cracked city map/sign pointing outward toward the districts and perimeter wall.
   - First weak patrol enemies (Chasers) wander near the first avenue out of the plaza — learn movement, aiming, shooting, and Dash.

---

### Act I — The City & First Contact

3. **[PLAYER ACTION — Entering Your First Building]**
   - Approach a nearby apartment or office building and step through the doorway.
   - Roof fades away to reveal the **top-down interior floor** (Floor 1).
   - Clear enemies inside, loot a crate, and take the **stairwell up to Floor 2** (top-down view swaps cleanly to the upper floor) to find a flickering terminal or survivor camp.

4. **[CUTSCENE — Radio Call / First Character]**
   - On the upper floor, an old radio crackles to life (**Mira**).
   - She's surprised you're awake and tells you the city is walled off from the mainland. She points you toward a mid-city tower where she claims there's a way past the outer wall — and asks you to drop a marker / restore power so she can track you.
   - **Choice Prompt:**
     - *Share your location* (Mira opens shortcut supply drops later, gains trust, tracks your position).
     - *Stay silent / lie* (Mira becomes cautious; fewer free hints, but you stay off enemy tracking).

5. **[PLAYER ACTION — Mid-City Exploration]**
   - Navigate outward from the center into **Zone 2**; enemies become tougher and more varied (Sprinters, Splitters, Shooters).
   - Explore multiple **multi-floor buildings**: fight room-to-room, move higher for rooftop vantage points/loot/zip-lines or downward into locked basements.
   - Restore power or locate a keycard to reach **Kestrel's hideout**.

6. **[CUTSCENE — Meeting Kestrel (Trust Choice)]**
   - Inside a fortified upper-floor apartment, **Kestrel** aims a shotgun at you before lowering it.
   - They recognize something strange about you (e.g., a faded tag/mark or how fast you recover) and warn you that the walls aren't keeping something *out* — they're keeping *you* in.
   - **Choice Prompt:**
     - *Trust Kestrel* → Gives you a **basement access code** to a suspicious building and hints about the radio voice's real motives.
     - *Push back / Leave* → Kestrel stays neutral/hostile; you'll have to break into the outer ring or find the lab entrance yourself via clues/combat.

---

### Act II — Pushing Outward & Finding the Descent

7. **[PLAYER ACTION — Crossing Toward the Outer Ring]**
   - Push farther from the center toward **Zone 3** (noticeable spike in difficulty: armored Tanks, tighter street ambushes, stronger Shooter squads).
   - Reach a sealed section of the **Perimeter Wall**: see the mainland far beyond, locked heavy gates, and security turrets/barriers you cannot break through yet.
   - *Player realization: Brute force at the wall won't work yet — you need clearance or a sabotage key from beneath the city.*

8. **[CUTSCENE — Wall Lockdown & Clue]**
   - Approaching the outer gate triggers an alarm scan — a cold automated voice reads out an unknown subject ID matching you, sealing the gate shut.
   - Camera pans back briefly toward a flagged central-mid district building (or your radio pings with an urgent message from **Mira** or **Kestrel**, depending on who you trusted).

9. **[PLAYER ACTION — The Building Descent]**
   - Fight your way back to the flagged building and enter it.
   - Move **downward floor by floor** (Floor 1 → Basement → Sub-Basement) instead of climbing up.
   - Unlock or blast open a rusted elevator shaft / hatch behind a false wall.

10. **[CUTSCENE — Descending Into the Dark]**
    - Heavy metal doors grind open onto an industrial elevator/stairwell descending beneath the city.
    - Flickering emergency lights illuminate cracked glass tubes and overgrown cables as the title banner subtly displays: **Underground Lab**.

---

### Act III — The Run-Down Lab (The Truth)

11. **[PLAYER ACTION — Navigating the Lab]**
    - Dark, cramped, atmospheric hallways contrasted against the open circular city above.
    - Fight corrupted/abandoned lab security and tougher experiment enemies.
    - Activate backup generators / hack terminals to unlock the main chamber while uncovering short environmental logs (broken pods, clipboard notes, test charts).

12. **[CUTSCENE — The Experiment Reveal]**
    - In the central observation room, you find a shattered containment pod bearing **your own tag** — alongside surveillance footage of the exact plaza where you woke up.
    - **Truth:** The island city was built as a walled testing ground. Your amnesia wasn't an accident; every step outward was a stress test measured against escalating threats.
    - **Mira** (or **Dr. Vance**, if you kept Mira out) steps out or overrides the intercom to explain their role.
    - **Major Choice Prompt:**
      - *Side with Mira* — Accept the extraction deal and keep the lab's data intact.
      - *Side with Vance / Kestrel* — Sabotage the lab core and broadcast the island's truth to the mainland.
      - *Trust Nobody (Lone Wolf)* — Take the master override key for yourself and overload the facility on your way out.

13. **[PLAYER ACTION — Lab Escape / Boss Encounter]**
    - Triggering your decision wakes the **Lab Security Lockdown** (mini-boss / heavy wave + optional collapsing lights/timers).
    - Defeat the guardian (or survive the override countdown) to claim the **Master Wall Clearance Key** (and optionally an experimental weapon/ability).
    - Fight back up to the surface elevator.

---

### Act IV — The Perimeter & Escape

14. **[CUTSCENE — Returning to the Surface]**
    - Elevator doors open back into the city — now under alert/storm/sunset lighting reflecting your Act III decision.
    - The distant perimeter wall gate beacons light up across the map. Allies (if earned) meet you or radio in with support; betrayed NPCs may send ambushes or lock down a path.

15. **[PLAYER ACTION — Final Push to the Wall]**
    - Battle through **Zone 3** at peak intensity toward your branch's extraction point along the perimeter:
      - **Mira branch:** Fight to the **Outer Boat Dock** through the lower seawall gate.
      - **Kestrel / Vance branch:** Fight up a **multi-floor wall tower** (swapping floors via stairwells) to the **Rooftop Helipad**.
      - **Lone Wolf branch:** Assault the **Main Perimeter Wall Gate** head-on and blast through its heavy locks.
    - Hold the extraction zone / defeat the **Wall Warden** (final boss) while your escape opens up.

16. **[CUTSCENE — Ending (Branching Based on Trust Choices)]**
    - **Ending A — Clean Extraction (Trusted Mira · Small Boat):** You slip through the seawall onto a **small waiting boat** and pull out across dark water toward the mainland — *a final subtle hint reveals you're still being quietly monitored.*
    - **Ending B — Burn It Down (Trusted Kestrel / Vance · Helicopter):** A **helicopter** lifts off from the perimeter tower with you and surviving allies as the island walls collapse behind you and the lab's broadcast lights up radios across the mainland.
    - **Ending C — Lone Survivor (Trusted Nobody · Wall Gate):** You **break down the main wall gate** under heavy fire and force your way through into the open toward the mainland skyline — completely free, but uncertain who else might still be watching.

---

## Cutscene Style Ideas (To Keep Scope Indie-Friendly)
- **In-engine camera pans** (reuse existing `Camera2D` smoothing) + short **letterbox bars** at top/bottom of screen.
- **Character portraits + short punchy dialogue boxes** (no full voice acting required — subtle synth blips like your existing `Sfx` autoload work great).
- **World-triggered beats** (stepping through a doorway, hitting a floor, approaching the wall) rather than long passive movies so control returns quickly.

---

## Locked Decisions
- [x] **Title:** The GoDemi Project
- [x] **Tone:** Survival thriller with a bit of mystery
- [x] **NPC roster:** Mira (Radio Voice), Kestrel (Scavenger), Dr. Vance (Janitor) — personalities locked
- [x] **Ending routes:**
  - Ending A (Mira): Small boat extraction
  - Ending B (Kestrel / Vance): Helicopter extraction
  - Ending C (Lone Wolf): Breaking down the wall gate
- [x] **Multi-floor mechanic:** Fade roof out on entry + stairwell trigger swapping floor layers inside buildings
