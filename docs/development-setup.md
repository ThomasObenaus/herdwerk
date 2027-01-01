# Development setup (Linux)

This guide prepares a Linux machine (tested against Ubuntu 26.04) to build Herdwerk and run it on a physical Android phone over USB.

## What you need

| Component                                  | Version                       | Why                                                                   |
| ------------------------------------------ | ----------------------------- | --------------------------------------------------------------------- |
| JDK                                        | 21                            | Runs the Gradle build (Gradle 9.9.4 and Android Gradle Plugin 9.5.3)  |
| Visual Studio Code                         | current stable                | Editor                                                                |
| Android SDK Command-line Tools             | latest                        | Provides `sdkmanager` to install the other SDK packages               |
| Android SDK Platform                       | Android 16 (API 36)           | `compileSdk` / `targetSdk` of the app                                 |
| Android SDK Build-Tools                    | 36.0.0                        | Packages the APK (minimum for Android Gradle Plugin 9.5)              |
| Android SDK Platform-Tools                 | latest                        | Provides `adb` for installing onto the phone                          |
| Android udev rules                         | distro package                | Lets your user access the phone over USB                              |
| Android phone                              | Android 6.0 (API 23) or newer | Target device                                                         |
| Android Emulator + system image (optional) | latest / Android 15 (API 35)  | Virtual phone on the laptop, see step 8                               |

Gradle itself does not need to be installed. The project uses the Gradle wrapper (`./gradlew`), which downloads the pinned Gradle version on first use.

## 1. Install JDK 21

A JDK (not just a JRE) is required. The build is tested with JDK 21, so point Gradle at JDK 21 explicitly even if a newer JDK is installed.

```bash
sudo apt update
sudo apt install openjdk-21-jdk
```

Add to `~/.bashrc` (or your shell's profile), then open a new terminal:

```bash
export JAVA_HOME=/usr/lib/jvm/java-21-openjdk-amd64
```

Verify:

```bash
"$JAVA_HOME/bin/javac" -version   # javac 21.x
```

## 2. Install the Android SDK command-line tools

1. On <https://developer.android.com/studio#command-tools>, under **Command line tools only**, download the Linux zip (`commandlinetools-linux-<version>_latest.zip`).
2. Unpack it into the SDK directory. `sdkmanager` only works from `cmdline-tools/latest`, so the unpacked `cmdline-tools` folder must be renamed:

   ```bash
   mkdir -p ~/Android/Sdk/cmdline-tools
   cd ~/Android/Sdk/cmdline-tools
   unzip ~/Downloads/commandlinetools-linux-*_latest.zip
   mv cmdline-tools latest
   ```

3. Add the SDK to your environment in `~/.bashrc` and open a new terminal:

   ```bash
   export ANDROID_HOME="$HOME/Android/Sdk"
   export PATH="$ANDROID_HOME/platform-tools:$ANDROID_HOME/cmdline-tools/latest/bin:$PATH"
   ```

## 3. Install the required SDK packages

Read and accept the SDK licenses, then install the packages the project needs:

```bash
sdkmanager --licenses
sdkmanager "platform-tools" "platforms;android-36" "build-tools;36.0.0"
```

Use the `adb` from the SDK. Do not also install Ubuntu's `adb` package; two different `adb` versions fight over the same server.

## 4. Allow USB access to the phone

Install the udev rules for Android devices and make sure your user is in the `plugdev` group:

```bash
sudo apt install android-sdk-platform-tools-common
groups | grep -w plugdev || sudo usermod -aG plugdev "$USER"
```

If you were added to `plugdev`, log out and back in. Unplug and replug the phone after installing the rules.

## 5. Prepare the phone

1. **Settings > About phone**: tap **Build number** seven times to enable Developer options (on some brands it is under **Software information**).
2. **Settings > System > Developer options**: turn on **USB debugging**.
3. Connect the phone with a **data-capable** USB cable (many charging cables carry power only).
4. Unlock the phone and accept **Allow USB debugging?** for this computer. Check **Always allow from this computer**.
5. If the phone is still not detected, pull down the notification shade and set the USB mode to **File transfer**.

## 6. Verify the setup

```bash
"$JAVA_HOME/bin/java" -version         # 21.x
adb version                            # from ~/Android/Sdk/platform-tools
sdkmanager --list_installed            # shows platforms;android-36, build-tools;36.0.0, platform-tools
adb devices                            # your phone listed with state "device"
```

`adb devices` states:

| State            | Meaning                       | Fix                                                                                                                                     |
| ---------------- | ----------------------------- | --------------------------------------------------------------------------------------------------------------------------------------- |
| `device`         | Ready                         | –                                                                                                                                       |
| `unauthorized`   | Debugging prompt not accepted | Unlock the phone and accept the prompt. If it does not appear: Developer options > **Revoke USB debugging authorizations**, then replug |
| `no permissions` | udev rules missing            | Repeat step 4, then replug                                                                                                              |
| (not listed)     | Not connected for data        | Try another cable/port, enable USB debugging, set USB mode to **File transfer**                                                         |

## 8. Optional: run on an emulator

The Android emulator runs a virtual phone (an "AVD", Android Virtual Device) on your laptop. You can use it instead of, or alongside, a real phone.

### 8.1 Check hardware virtualization

The emulator needs KVM to run at a usable speed. Check that your user can access it:

```bash
[ -r /dev/kvm ] && [ -w /dev/kvm ] && echo ok
```

If this does not print `ok`:

1. Enable virtualization (Intel VT-x or AMD-V/SVM) in the BIOS/UEFI settings.
2. Add your user to the `kvm` group, then log out and back in:

   ```bash
   sudo usermod -aG kvm "$USER"
   ```

Plan for about 2 GB of free RAM while the emulator runs and about 8 GB of free disk for the emulator, the system image, and the virtual phone's storage.

### 8.2 Install the emulator and a system image

The system image is the Android version that runs inside the virtual phone. This downloads about 2 GB:

```bash
sdkmanager "emulator" "system-images;android-35;google_apis;x86_64"
```

Add the emulator to your `PATH` in `~/.bashrc` and open a new terminal:

```bash
export PATH="$ANDROID_HOME/emulator:$PATH"
```

Verify:

```bash
emulator -version
emulator -accel-check        # should report that KVM is installed and usable
sdkmanager --list_installed  # now also lists emulator and system-images;android-35;google_apis;x86_64
```

### 8.3 Create the virtual phone

Create an AVD named `herdwerk-api35` with the Pixel 6 screen size. Answer `no` when asked about a custom hardware profile:

```bash
make emulator.create
```

Verify:

```bash
emulator -list-avds          # shows herdwerk-api35
```

`avdmanager list device` shows other screen sizes you can use instead of `pixel_6`.

### 8.4 Start the emulator and deploy

```bash
make emulator.start
```

## 9. Set up VS Code

Open the repository folder in VS Code and install these extensions:

- **Kotlin by JetBrains** (`JetBrains.kotlin-server`) for Kotlin highlighting, completion, and navigation.
- **Gradle for Java** (`vscjava.vscode-gradle`) for running Gradle tasks from the sidebar.

```bash
code --install-extension JetBrains.kotlin-server
code --install-extension vscjava.vscode-gradle
```

Kotlin support for Android projects in VS Code is less complete than in Android Studio: there are no Compose previews and no Android debugger. Check UI changes on the phone after each build. If you ever need those tools, Android Studio can open this project and use the same `~/Android/Sdk` without any project changes.
