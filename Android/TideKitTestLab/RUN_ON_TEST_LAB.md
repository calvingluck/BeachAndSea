# Running TideKit's tests on Firebase Test Lab

Two files, built December 13, 2026 from branch `android/tidekit-build` (commit `68987b3`), Swift 6.4.3, ARM64:

- `app-debug.apk`: the app under test (an empty host app)
- `app-debug-androidTest.apk`: the test; it runs all 110 TideKit Swift tests on the device

## In the Firebase console (Mac)

1. Open https://console.firebase.google.com and choose a project (or **Add project**; the free Spark plan is enough).
2. In the left menu: **Run › Test Lab**.
3. **Run a test › Instrumentation**.
4. **App APK:** upload `app-debug.apk`. **Test APK:** upload `app-debug-androidTest.apk`.
5. **Continue**, pick one or two **physical** ARM64 phones (Android 9 or later), then **Start tests**.

## Or with gcloud on the Mac

```
gcloud firebase test android run --type instrumentation \
  --app app-debug.apk --test app-debug-androidTest.apk \
  --device model=MODEL_ID,version=API_LEVEL
```

`gcloud firebase test android models list` lists the MODEL_ID and API_LEVEL values.

## Reading the result

- **Passed:** all 110 Swift tests passed on Android.
- **Failed:** the failure message lists the failing tests. Open the test case's **Logs** and filter for `TideKitTests` for the full output.

These APKs were never run on a device before Test Lab, so a failure could also come from the test app itself
(for example, if it can't start the test runner). The logs show which.

## Rebuilding the APKs

From this folder, with the Swift SDK for Android, the Android NDK and the Android SDK installed:

```
ANDROID_NDK_HOME=/path/to/android-ndk ./make_payload.sh
echo "sdk.dir=/path/to/android-sdk" > local.properties
gradle assembleDebug assembleDebugAndroidTest
```

The APKs land in `app/build/outputs/apk/`. `payload/` and the build output are not committed.
