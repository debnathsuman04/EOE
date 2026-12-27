# ECHOES OF EARTH — Phase 0: Master Game Design & Feasibility Document

**Studio:** SuPra Studio | **Creator:** Suman Debnath  
**Version:** 0.1.0 (Phase 0 Lock)  
**Target Platform:** Android (API 26+ / Android 8.0+, Vulkan preferred, OpenGL ES 3.2 fallback)

---

## 1. Core Premise (Reality + Consistent Fiction)

- **Scientific Reality:** Earth's crust, ice cores, magnetic strata, and living root/fungal ecosystems physically record planetary history (earthquakes, climate shifts, geomagnetic reversals).
- **Fictional Phenomenon (Consistent Rules):** Along a deep Himalayan-to-coastal fault corridor lies **Piezolite**, a rare crystalline mineral vein that stores and replays localized physical, acoustic, and biological **Echoes** whenever geomagnetic storms hit harmonic resonance.
- **Strict Epistemic Rule:** The in-game **Field Journal** always separates entries into two clear badges:
  - `[VERIFIED SCIENCE]` — Real-world physics, geology, biology, chemistry, and engineering principles.
  - `[ANOMALY NOTES]` — In-world fictional hypotheses regarding Piezolite and the Echoes.

## 2. Protagonist & Curiosity Loop

- **Protagonist:** Dr. Aria Sen, field geophysicist dispatched to investigate a silent seismic monitoring station (*Outpost Zero*).
- **Core Loop:** `Discover -> Investigate -> Understand -> Overcome -> Reveal -> Unlock Next Mystery`
- **Thriller Philosophy:** Psychological tension through environmental clues, acoustic silence, shifting spatial cues, and scientific uncertainty—never cheap jump-scare spam or pay-to-progress walls.

## 3. 12-Level Campaign Breakdown (4 Chapters)

| Ch | Lvl | Title | Biome / Atmosphere | Core Mechanic | Real-World Learning |
| :--- | :---: | :--- | :--- | :--- | :--- |
| I | 1 | Outpost Zero | Misty Pine Ridge, Dawn | Touch movement, inspection, Seismic Triangulation | Seismology (P-wave vs S-wave triangulation) |
| I | 2 | The Singing Ravine | Wet Slate Canyon, Rain | Pinch-zoom scan, acoustic resonator drag-drop | Resonance frequencies & rock acoustics |
| I | 3 | The Glass Sinkhole | Subterranean Limestone Cavern | 3D object rotation, CO2 pocket avoidance | Karst geology, gas density, cave ecology |
| II | 4 | The Overgrown Observatory | Sunlit Cloud Forest | Field Spectrometer lens/filter calibration | Optics, light spectrums, botany |
| II | 5 | Saltwater Mirror | Tidal Mangrove Flats | Interactive map plotting, salinity tests | Osmosis, tidal cycles, coastal ecology |
| II | 6 | The Basalt Archive | Volcanic Columns | Magnetic lock & compass deflection puzzles | Geomagnetism & basalt column formation |
| III | 7 | Stormfront Station | High-Altitude Weather Tower | Time-sensitive grounding rod stabilization | Atmospheric electricity & Faraday shielding |
| III | 8 | The Shifting Corridor | Flooded Research Bunker | Acoustic + compass echo verification | Wave interference & deductive logic |
| III | 9 | The Whiteout Crossing | Glacial Ridge, Night | Thermal/battery survival traversal | Thermodynamics & ice-core stratigraphy |
| IV | 10 | The Deep Array | Underground Geothermal Vault | Multi-system pressure & spectrum locks | Geothermal engineering & fluid pressure |
| IV | 11 | Fracture Point | Collapsing Echo Valley | Multi-stage dynamic environmental navigation | Ecological interdependence & dampening |
| IV | 12 | The Resonance Chamber | Heart of the Piezolite Vein | Final harmonic calibration + 3 moral endings | Synthesis of all scientific principles |

## 4. Touchscreen Ergonomics & Accessibility

- **Primary Orientation:** Landscape (16:9 / 20:9 adaptive safe-area HUD).
- **Zero-Clutter Controls:** Floating left-thumb virtual joystick, right-thumb camera look, tap-to-inspect, hold-to-interact, pinch-to-zoom, two-finger 3D object rotation, drag-and-drop puzzle pieces.
- **Accessibility:** Customizable HUD offset positions, camera/joystick sensitivity sliders, **One-Handed Mode** (shifts primary interaction cluster to dominant thumb), and optional haptic feedback toggle.

## 5. Adaptive Background Music & Audio Architecture

- **5 Independent Mix Buses:** Master, Music (BGM), SFX, Dialogue, Ambient.
- **5 Dynamic BGM Stems:**
  1. `Ambient` — Wind, rain, distant geological hum.
  2. `Exploration` — Minimalist piano & atmospheric pads.
  3. `Tension` — Low cello drone & rhythmic sub-pulse.
  4. `Discovery` — Warm harmonic strings on clue/science breakthroughs.
  5. `Silence` — Intentional complete music drop before major revelations.

## 6. Performance & Thermal Targets (Android)

- **Baseline Hardware (Mid-Range Android, e.g., Dimensity 7300 / Snapdragon 7s Gen 2):** Stable **30 FPS** at Medium/High preset, < 1.5 GB RAM, zero thermal throttling over 30-minute sessions.
- **High-End Hardware:** Stable **60 FPS** at Ultra preset.
- **Graphics Scalability Presets:** Low, Medium, High, Ultra (controls render scale 0.75x–1.0x, shadow cascades, MSAA, and post-processing bloom/vignette).

## 7. Asset & Licensing Register (Template)

| Asset ID | Category | Source / Author | License | Usage Verified |
| :--- | :--- | :--- | :--- | :---: |
| `EOE-CODE-001` | Core C# & Kotlin Scripts | SuPra Studio (Suman Debnath) | Proprietary (All Rights Reserved) | Yes |
| `EOE-SHDR-001` | Piezolite URP Shader | SuPra Studio | Proprietary (All Rights Reserved) | Yes |
| `EOE-ART-TBD` | Level 1 PBR Environment | Pending (Polyhaven CC0 / Custom Blender) | CC0 / Original | Pending |
| `EOE-BGM-TBD` | Original Adaptive Stems | Pending (Original Composition) | Original / Licensed | Pending |
