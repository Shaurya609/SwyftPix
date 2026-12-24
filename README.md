<p align="center">
  <img src="assets/images/icon.png" alt="SwyftPix app icon" width="112">
</p>

# SwyftPix

SwyftPix is an Android app for reviewing and cleaning up files on your phone. Pick a category, preview each file, then swipe right to keep it or left to move it to SwyftPix Trash. Open Trash to restore a file or permanently delete it from the device.

SwyftPix is in early Android testing. The current app source lives on [`phase-2d-retention`](https://github.com/Shaurya609/SwyftPix/tree/phase-2d-retention).

## What you can review

| Category | In-app support |
| --- | --- |
| Photos, videos, and audio | Image previews and video or audio playback |
| PDF and plain text | Page navigation and zoom for PDFs, plus a text viewer |
| Word, PowerPoint, and Excel | Visual DOCX, PPTX, and XLSX previews, including PowerPoint slide navigation and Excel worksheet tabs |
| Archives and APKs | Browse and review files by category |

Review decisions and Trash entries are saved locally. You can set a retention period or keep files in Trash until you restore or delete them. Complex Office layouts are still being refined and may look different from the original.

## Test on Android

[Download the latest Android APK from GitHub Releases](https://github.com/Shaurya609/SwyftPix/releases/latest).

1. Download **SwyftPix.apk** and open it on an ARM64 phone running Android 11 or newer. If you have an older privately shared tester build, read the release notes before uninstalling it.
2. Open SwyftPix, tap **Allow Storage Access**, and enable **All Files Access** in Android Settings. Return to the app to choose a category.
3. Try reviewing and restoring a disposable file. To test permanent deletion, use a disposable copy and verify that it disappears from the phone's file manager as well as SwyftPix Trash.

File discovery and previews run on the device. On Home, **Check for app updates** looks for a newer signed release on GitHub. When an update is available, SwyftPix verifies the download before Android asks for installation approval.

Found a bug? Include your phone model, Android version, SwyftPix version, and steps to reproduce when you [open an issue](https://github.com/Shaurya609/SwyftPix/issues).

## Run from source

Install Node.js and npm, JDK 17, and Android Studio with the Android SDK and platform tools. Set `ANDROID_HOME` to your SDK location and connect a device with USB debugging enabled or start an Android emulator.

```sh
git clone --branch phase-2d-retention https://github.com/Shaurya609/SwyftPix.git
cd SwyftPix
npm ci
npx expo run:android
```

SwyftPix uses Expo SDK 54, React Native, TypeScript, SQLite, and custom Android modules written in Kotlin. The development build includes the native preview and storage modules. Once the build is installed, use `npx expo start --dev-client` for JavaScript and TypeScript changes. Rebuild with `npx expo run:android` after changing native code.

```sh
npx tsc --noEmit
git diff --check
```

See the [Android release guide](https://github.com/Shaurya609/SwyftPix/blob/phase-2d-retention/docs/ANDROID_RELEASE.md) for standalone APK builds, signing, and publishing updates.
