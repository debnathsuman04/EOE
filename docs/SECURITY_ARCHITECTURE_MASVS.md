# ECHOES OF EARTH — Security & Privacy Architecture (OWASP MASVS)

**Baseline:** OWASP Mobile Application Security Verification Standard (MASVS v2)  
**Deployment Model:** Offline-First, Single-Player, Zero-Telemetry, Ad-Free

---

## 1. Permission Minimization (MASVS-PLATFORM)

- **Dangerous Runtime Permissions Requested:** `NONE` (0).
- **Network Permission (`INTERNET`):** Omitted in v0.1.0 offline-first release. The game functions 100% offline with zero analytics, zero ads, and zero account wall.
- **Manifest Hardening (`Assets/Plugins/Android/AndroidManifest.xml`):**
  - `android:allowBackup="false"` — Prevents ADB backup extraction of private save data.
  - `android:usesCleartextTraffic="false"` — Blocks plaintext HTTP even if future optional online features are added.
  - `android:debuggable` — Strictly `false` in release builds (enforced by CI).

## 2. Cryptographic Save Storage (MASVS-STORAGE & MASVS-CRYPTO)

- **Storage Location:** App-private internal storage (`Context.getFilesDir()/eoe_saves/`), inaccessible to other apps on non-rooted Android devices.
- **Encryption:** `AES/GCM/NoPadding` (256-bit key, 128-bit authentication tag, fresh 12-byte random IV per save).
- **Key Management:** Hardware-backed **Android Keystore** (`AndroidKeyStore`, key alias `com.suprastudio.eoe.savekey.v1`). Raw key bytes never leave the Keystore and are never hardcoded in C#, Kotlin, or APK assets.
- **Corruption Recovery:** Atomic write pattern:
  1. Write encrypted payload + SHA-256 checksum to `save_slot.tmp`.
  2. Rotate previous valid `save_slot.dat` to `save_slot.bak`.
  3. Rename `save_slot.tmp` to `save_slot.dat`.
  4. On load, if primary file fails GCM authentication or checksum, automatically recover from `save_slot.bak`.

## 3. Release Signing & Secret Hygiene (MASVS-CODE)

- Keystores (`*.keystore`, `*.jks`) and passwords are strictly excluded via `.gitignore`.
- CI builds sign release AABs using GitHub Encrypted Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASS`, `ANDROID_KEYALIAS_NAME`, `ANDROID_KEYALIAS_PASS`).

## 4. Documented Limitations of Offline Tamper Protection

Per Section 9 of the Master Brief, we explicitly document real-world security boundaries:

1. **Rooted / Instrumented Devices:** On a rooted Android device with Frida/Xposed, a determined local attacker with root privileges can still inspect process memory at runtime while the game is decrypted in RAM.
2. **Offline Single-Player Trade-Off:** Because EOE is offline-first and respects user privacy, there is no remote DRM server. Keystore AES-GCM protects against casual save-file tampering, ADB extraction, and accidental corruption—not nation-state or root-level memory dumping.
3. **Future Online Features:** If cloud saves or leaderboards are ever added in a later release, **Google Play Integrity API** attestation, TLS 1.3 certificate pinning, and server-side state validation will be mandatory before launch.
