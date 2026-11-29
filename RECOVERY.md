# أثر لا ينقطع — Recovery baseline

Original release: 1.0.2. Android package verified from the original APK manifest: `com.atharlayanqati.athr`; original versionCode: 3, versionName: 1.0.2.

This repository is a reconstruction, not the recovered original Dart source. The release APK contains compiled Flutter code and recoverable assets. Keep personal photos and signing credentials outside public version control.

Verified APK assets: Quran JSON, Hisn JSON, surah page index, Arabic fonts, Afasy and Makkah adhan recordings.

Reconstruction targets: RTL home, Quran reader, daily wird, Hisn, tasbih, prayer times, group khatmas, charity assistance, contact, Firebase integration and notifications. Validate each feature and Android signing before publishing an update.

## Reconstruction checkpoint (2026-11-28)
A minimal Flutter application with an offline persistent tasbih and compact Arabic home now exists. Other features are explicitly gated pending verified data and backend access; this is not a replacement for release 1.0.2. The supplied APK fails ZIP CRC/local-header validation for Quran, Hisn, font and adhan assets. Do not use recovered bytes as scripture. The original mushaf dependency and Google Play signing certificate cannot be established from this damaged APK. CI produces debug validation artifacts only; no Play update should be distributed from them.

## Memorial photo (2026-11-29)
The family-provided photo is intentionally excluded from public Git history. For a private local build copy it to `assets/memorial/father.png`. For GitHub Actions set repository secret `MEMORIAL_PHOTO_BASE64` to the base64 encoding of that PNG. Without the secret CI creates a transparent placeholder; its APK does not contain the photograph. The welcome screen still displays the memorial name, dua, and three-heart interaction. Settings allow hiding the welcome screen on subsequent launches.
