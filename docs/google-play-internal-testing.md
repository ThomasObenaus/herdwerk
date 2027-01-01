# Share a new Android app through Google Play

Use the **Internal testing** track to let up to 100 invited testers install and update your app through the Google Play Store. The app won't appear in public search. Once your release is active, share the opt-in link, not the bundle file.

The process has three parts:

1. [One-time manual setup](#part-1-one-time-manual-setup): create the app, the upload key, and the first release in Play Console. Google requires the first upload to be done by hand.
2. [Automation setup](#part-2-set-up-automated-uploads): give the project's Gradle build API access to Play Console.
3. [Release a new build](#part-3-release-a-new-build): the routine for every later build, run from the terminal.

All commands run from the project root on Linux.

## Part 1: One-time manual setup

### 1.1 Create the app in Play Console

If you already created the app in Play Console, skip to step 1.2.

1. Sign up for a [Google Play developer account](https://support.google.com/googleplay/android-developer/answer/6112435) if you don't have one. Google charges a one-time US$25 fee and asks you to verify your account. Complete any device verification shown on your dashboard.
2. Open [Play Console](https://play.google.com/console/), select **Create app**, and enter the name, package name, default language, and whether the app is free or paid. Complete the required declarations.
3. Use the `applicationId` from your Android module as the package name. For Herdwerk, it's `com.thomasobenaus.herdwerk` in [app/build.gradle.kts](../app/build.gradle.kts). Confirm it before uploading: you can't change the package name for this Play Console app after the first upload.

You can start an internal test before completing the public store listing.

### 1.2 Prepare the Android build

- Follow the [development setup](development-setup.md) to configure JDK 21 and the Android SDK command-line tools.
- Check the [current Google Play target API requirements](https://support.google.com/googleplay/android-developer/answer/11926878). For a new phone app under the Android 16 requirement, set `compileSdk = 36` and `targetSdk = 36` in [app/build.gradle.kts](../app/build.gradle.kts) and install that platform with `sdkmanager "platforms;android-36"`. You don't have to raise `minSdk` to match.
- Herdwerk starts at `versionCode = 1`. Each bundle you upload needs a higher `versionCode` than the previous one.

### 1.3 Create the upload key

The upload key signs every bundle you send to Google Play. Create it once and reuse it for all later releases. Persist the key in a password manager (e.g. bitwarden). Enter the password when `keytool` prompts you; don't put it on the command line.

```bash
(umask 077; keytool -genkeypair -keystore "$HOME/herdwerk-upload.p12" \
  -storetype PKCS12 -alias herdwerk-upload -keyalg RSA -keysize 2048 -validity 10000)
```

Back up the keystore and its password somewhere safe, outside the repository. If you lose it, you have to ask Google for an [upload key reset](https://developer.android.com/studio/publish/app-signing#reset_upload_key) before you can release again.

### 1.4 Build and sign the first bundle

Build the release bundle, then sign it with `jarsigner`, which prompts for the keystore password. The signed bundle goes into its own `play-upload` folder, which the automated uploads in Part 3 use too:

```bash
./gradlew :app:bundleRelease &&
mkdir -p app/build/outputs/play-upload &&
jarsigner -keystore "$HOME/herdwerk-upload.p12" \
  -signedjar app/build/outputs/play-upload/herdwerk-signed.aab \
  app/build/outputs/bundle/release/app-release.aab herdwerk-upload
```

Upload `app/build/outputs/play-upload/herdwerk-signed.aab`.

### 1.5 Upload the first release

1. In [Play Console](https://play.google.com/console/), select your app and go to **Test and release → Testing → Internal testing**. On the **Releases** tab, choose **Create new release**.
![alt text](test_release.png)
2. Follow the **Play App Signing** prompts. For a new app distributed only through Google Play, let Google generate and manage the app signing key. Your upload key signs the bundle you submit; Google's app signing key signs what testers install.
3. Under **App bundles**, click **Upload** and select `herdwerk-signed.aab`. Enter release notes describing what testers should try.
4. Click **Next**, fix any blocking errors, and confirm the rollout on **Internal testing**, not **Production**. Saving a draft doesn't make it available. If Play Console requires a review, follow the prompts in **Publishing overview** and wait for the release to become available.

If you can't create a release, check the app **Dashboard** for outstanding setup tasks and confirm your account has permission to release to testing tracks.

### 1.6 Invite testers and confirm the install

1. On the **Internal testing → Testers** tab, choose **Create email list** and add your own Google account and your testers' Google account addresses. Select the list for this track, add a feedback email or URL, and save.
2. Copy the opt-in link. A first release can take several hours before its link works. Test it on an Android device before sending it to the group.
3. Open the link using the same Google account that you added to the list. Join the test, follow the link to Google Play, and install the app. Launch it and check that you're seeing the expected build.
4. Send testers the opt-in link, tell them which account to use, and describe what to test. The tester list and opt-in link stay the same for later releases, and testers who stay opted in get updates through the Play Store.

## Part 2: Set up automated uploads

After the first manual upload, the [Gradle Play Publisher](https://github.com/Triple-T/gradle-play-publisher) plugin (GPP) uploads new bundles to the internal track through the [Google Play Developer API](https://developers.google.com/android-publisher/getting_started). The plugin is already configured in [app/build.gradle.kts](../app/build.gradle.kts) and runs through `./gradlew`, so there's nothing extra to install. It only needs an API key. Do these steps once per machine and account.

### 2.1 Create a service account for the API

1. In the [Google Cloud Console](https://console.cloud.google.com/projectcreate), create a project, or select an existing one.
2. Open the [Google Play Android Developer API](https://console.cloud.google.com/apis/api/androidpublisher.googleapis.com/) page for that project and click **Enable**.
3. Open [Service accounts](https://console.cloud.google.com/iam-admin/serviceaccounts), click **Create service account**, enter a name such as `herdwerk-release`, and click **Done**. You don't need to grant it any Google Cloud roles. Copy its email address, which ends in `.iam.gserviceaccount.com`.
4. Open the service account, go to **Keys → Add key → Create new key**, select **JSON**, and click **Create**. Your browser downloads the key file.



### 2.2 Grant the service account access in Play Console

1. In [Play Console → Users and permissions](https://play.google.com/console/users-and-permissions), click **Invite new users** and paste the service account email.
2. On the **App permissions** tab, add Herdwerk and select **Release apps to testing tracks**. Leave production permissions off so the key can't publish to the public store.
3. Click **Invite user**. The service account doesn't need to accept the invitation.

Permission changes can take a while to apply. If your first upload in Part 3 fails with a permission error right away, try again later.

### 2.3 Store the API key

Move the downloaded key out of your downloads folder and make it readable only by you. Never commit it; anyone with this file can release builds to your testers.

```bash
mkdir -p ~/.config/herdwerk
mv ~/Downloads/<downloaded-key>.json ~/.config/herdwerk/play-service-account.json
chmod 600 ~/.config/herdwerk/play-service-account.json
```

GPP reads the key from the `ANDROID_PUBLISHER_CREDENTIALS` environment variable, which the upload command in Part 3 sets for that one command. The key path isn't stored in the project.

## Part 3: Release a new build

Repeat these steps for every new build:

1. Increase `versionCode` in [app/build.gradle.kts](../app/build.gradle.kts), and update `versionName` if you want testers to see a new version name.
2. Run `make publish.release`. It asks whether you increased the version (Enter means yes), then builds, signs (prompting for the keystore password) and uploads the bundle. It does steps 3 and 4 below for you; use them if you want to run the steps by hand.

   The target uses the upload key at `~/herdwerk-upload.p12` and the API key at `~/.config/herdwerk/play-service-account.json`. Override them with `make publish.release UPLOAD_KEYSTORE=... PLAY_CREDENTIALS=...`.

3. Build and sign the bundle with the same upload key:

   ```bash
   ./gradlew :app:bundleRelease &&
   mkdir -p app/build/outputs/play-upload &&
   jarsigner -keystore "$HOME/herdwerk-upload.p12" \
     -signedjar app/build/outputs/play-upload/herdwerk-signed.aab \
     app/build/outputs/bundle/release/app-release.aab herdwerk-upload
   ```

4. Upload the bundle and roll it out on the internal track:

   ```bash
   ANDROID_PUBLISHER_CREDENTIALS="$(cat ~/.config/herdwerk/play-service-account.json)" \
     ./gradlew :app:publishReleaseBundle --artifact-dir app/build/outputs/play-upload
   ```

   GPP uploads **every** bundle in the `--artifact-dir` folder, so keep only `herdwerk-signed.aab` there. The track (`internal`) is set in the `play` block of [app/build.gradle.kts](../app/build.gradle.kts).

The new version usually reaches testers within minutes. Testers who are opted in get it as a regular Play Store update. You can check the release in Play Console under **Test and release → Testing → Internal testing**.

To add release notes, create `app/src/main/play/release-notes/<language>/default.txt`, using your app's default language code such as `en-US`, with up to 500 characters. Without this file, GPP reuses the previous release's notes.
