# The Torn Frame

A native **Godot 4.8** 3D neo-noir detective mystery game for **Android** (`arm64-v8a`, OpenGL ES 3 / `GL Compatibility`).

> **Download Android APK (`v1.0.0`, 85.7 MB, `arm64-v8a`):** [**Direct Download `the_torn_frame.apk`**](https://github.com/shivamchess/the-torn-frame/raw/releases/the_torn_frame.apk)  
> *(Or browse the [`releases` branch](https://github.com/shivamchess/the-torn-frame/tree/releases). Debug-signed build — allow installing from unknown sources if Android prompts.)*

---

## Story — Chapter 1

1. **Investigation Site 04 (*Old Banyan Lane*):** Begin late at night on a rain-soaked courtyard wrapping up a routine callout. Three small diegetic tasks (Brass Key, Damp Torn Photo Scrap, Field Folder) teach first-person touch movement, look, and inspection before leading you back to your sedan.
2. **Detective Office Hub:** Return to your quiet office, place the folder on your desk under the banker's lamp, and inspect the spotlighted **cork bulletin board** displaying a **half-torn vintage family poster**. Pinning the Site 04 scrap locks the jagged edges together — ending Chapter 1 on the mystery hook.

---

## In-Engine 3D Screenshots

| Live Title Screen | Site 04 Gameplay |
| :---: | :---: |
| ![Title Screen](screenshots/01_title_screen.png) | ![Site 04 Gameplay](screenshots/02_site_gameplay.png) |

| Inspecting Marker 02 Clue | Detective Office Hub |
| :---: | :---: |
| ![Torn Scrap Clue](screenshots/03_site_scrap_clue.png) | ![Detective Office](screenshots/04_office_entrance.png) |

| Bulletin Board (Before) | Chapter 1 Reveal (Matched Tear) |
| :---: | :---: |
| ![Half-Torn Poster](screenshots/05_board_half_torn.png) | ![Chapter 1 Reveal](screenshots/06_board_reveal.png) |

---

## Controls (Android)
- **Left thumb:** Virtual joystick to walk
- **Right thumb:** Swipe anywhere to look around
- **Amber action button:** Appears automatically when facing clues/objects (`PICK UP KEY`, `INSPECT SCRAP`, `COLLECT FOLDER`, `RETURN TO OFFICE`, `PLACE CASE FOLDER`, `EXAMINE BOARD`, `TOGGLE LAMP`)
- **Top-right `FILES`:** Open collected evidence drawer

## Tech Stack
- **Engine:** Godot 4.8 (`GL Compatibility` / OpenGL ES 3)
- **3D Assets:** 20 real beveled `.glb` models built via headless Blender 4.0 scripts (`tools/build_office_assets.py`, `tools/build_site_assets.py`)
- **Textures:** Seamless PBR albedo + normal + roughness sets, vintage family portrait programmatically torn with fibrous edges (`tools/process_textures.py`)
- **Audio:** Procedural WAV rain ambience, office hum, wet/wood footsteps, clue chime, pushpin, lamp click, car transition, and mystery sting (`tools/generate_audio.py`)
- **Build:** `com.tornframe.mystery`, Android 7.0+ (`minSdkVersion 24`, `targetSdkVersion 36`), debug-signed `arm64-v8a` APK
