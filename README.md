# ECHOES OF EARTH (EOE)

**A SuPra Studio Original**  
**Creator:** Suman Debnath | **Studio:** SuPra Studio  
**Platform:** Android (Landscape, 100% Touchscreen, Offline-First)  
**Genre:** Cinematic Adventure / Thriller / Exploration / Scientific Mystery

---

## Architecture: The Hybrid "Best of Both Worlds" Approach

A single Android APK cannot bundle both Unity and Unreal Engine runtimes simultaneously without exceeding mobile RAM and APK size limits. Instead, **ECHOES OF EARTH** uses a production-proven **Hybrid Architecture**:

1. **Android Runtime (Unity 2022.3 LTS — URP + Vulkan):** Lightweight APK footprint, rock-solid 30–60 FPS thermal control on mid-range Android hardware, fast custom touchscreen UX, and full compatibility with free GitHub Actions CI (`game-ci/unity-builder`).
2. **Unreal-Grade Visual Pipeline:** PBR material workflow compatible with Fab / Quixel Megascans textures, ACES Filmic color grading, baked global illumination + real-time accent shadows, and custom URP HLSL shaders (such as `EoE_PiezoliteResonance.shader`).
3. **Hardened Native Android Security (Kotlin + OWASP MASVS):** Offline-first native plugin (`EoESecureVault.kt`) using Android Keystore `AES/GCM/NoPadding` encryption, atomic save rotation with `.bak` corruption recovery, and zero dangerous runtime permissions.

## Current Milestone Status (Honest Acceptance Log)

Per Section 13 of the Master Brief, unfinished systems are tracked transparently:

- [x] **Phase 0:** Complete 4-Chapter / 12-Level GDD, Science-vs-Fiction Field Journal spec, OWASP MASVS Security Architecture, and Termux/GitHub CI workflow.
- [x] **Phase 1 (Code Foundation):** Core touchscreen controller (`TouchControlRig.cs`), Level 1 real physics puzzle (`SeismicTriangulationPuzzle.cs`), adaptive multi-stem BGM controller (`AdaptiveMusicController.cs`), encrypted Android Keystore vault (`EoESecureVault.kt` + `SecureSaveManager.cs`), and custom URP Piezolite shader.
- [ ] **Phase 1 (Pending in Unity Editor / CI):** Importing 3D environment meshes/PBR textures for Level 1 (*Outpost Zero*), wiring the Unity `.unity` scene hierarchy, adding original `.ogg`/`.wav` audio stems, and running on-device Android profiling & screen recordings.

## Quick Start (Termux -> GitHub)

See [`docs/TERMUX_GITHUB_UPLOAD_GUIDE.md`](docs/TERMUX_GITHUB_UPLOAD_GUIDE.md) for step-by-step Termux commands to push this archive to your new GitHub repository and enable automated Android builds.

## Repository Layout

- `docs/` — Phase 0 Master GDD, OWASP MASVS Security Architecture, Termux Upload Guide.
- `Assets/_EOE/Scripts/Core/` — Modular C# gameplay, touch, audio, puzzle, and save systems.
- `Assets/_EOE/Shaders/` — Custom URP HLSL photorealistic & anomaly shaders.
- `Assets/_EOE/Data/` — Structured 12-level campaign definitions (`campaign_levels.json`).
- `Assets/Plugins/Android/` — Hardened `AndroidManifest.xml` and `EoESecureVault.kt` Keystore plugin.
- `.github/workflows/` — Automated security/integrity verification + Unity Android APK/AAB CI pipeline.
- `scripts/validate_repo.py` — Automated pre-build validation script.
