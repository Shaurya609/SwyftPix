# SwyftPix standalone Android distribution

SwyftPix uses Expo as its build framework, not Expo Go. A release build bundles the JS and assets into the APK. For a local test build, install the lockfile dependencies, run `npx expo prebuild --platform android --no-install`, then run `gradlew.bat :app:assembleRelease` from `android`. Never distribute the resulting APK if it was signed by Expo's debug/test key.

## Public release checklist

1. Select and securely retain the production Android signing key. Do not put it or its password in Git. All future APKs for `com.swyftpix.app` must use the same certificate. A differently signed dev/test installation may require a separate device or an explicit user-controlled backup and uninstall before migration.
2. Increment `expo.android.versionCode` each release and set `expo.version` to the new three-component version. Generate the native files, build a release artifact and sign it with the production Android key. Verify the signature and package ID with Android SDK tools.
3. Use a distinct offline RSA metadata signing key. Embed its base64 X.509 SubjectPublicKeyInfo (public key only) as `modules/swyftpix-media-delete/android/src/main/assets/swyftpix-update-public-key.b64` before building the first production APK. No metadata public key is included in this development candidate; the update check fails closed.
4. Create a GitHub release in `Shaurya609/SwyftPix` tagged `vMAJOR.MINOR.PATCH`. Attach the signed APK as `SwyftPix.apk`. Write the exact-byte UTF-8 `update.json` using this format (values shown are an example):

        {"packageName":"com.swyftpix.app","versionCode":2,"versionName":"1.0.1","bytes":123456,"sha256":"<64 lowercase hex characters>","tag":"v1.0.1"}

   Compute byte count and SHA-256 from the final signed APK. Sign the exact manifest bytes using RSA PKCS#1 v1.5 / SHA-256 and encode the signature in base64 as `update.sig`. Attach both files before publishing. The public key is embedded at build time, and metadata does not carry a redirect destination.
5. Verify on two explicitly approved test devices or emulator images: install version N, verify newer version detection; test the OS permission and confirmation, then update to version N+1 and check that app state is preserved. Independently verify unsigned metadata, altered APK, wrong APK certificate/package and old version are rejected. Validate publisher and Android sideload requirements before public launch.

The updater checks a pinned repository and metadata key, version code, exact size and digest, APK package and signer continuity. It delegates approval and installation to Android; it never installs silently. Download only occurs after the user asks. No release or signing configuration has been published.
