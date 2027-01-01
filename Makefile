APP_ID := com.thomasobenaus.herdwerk
APK := app/build/outputs/apk/debug/app-debug.apk
ANDROID_HOME ?= $(HOME)/Android/Sdk
ADB ?= adb
SDKMANAGER ?= $(ANDROID_HOME)/cmdline-tools/latest/bin/sdkmanager
AVDMANAGER ?= $(ANDROID_HOME)/cmdline-tools/latest/bin/avdmanager
EMULATOR ?= $(ANDROID_HOME)/emulator/emulator

AVD_NAME ?= herdwerk-api35
AVD_DEVICE ?= pixel_6
AVD_IMAGE ?= system-images;android-35;google_apis;x86_64
EMULATOR_MEMORY ?= 2048
EMULATOR_GPU ?= host
EMULATOR_FLAGS ?=
EMULATOR_SERIAL ?= emulator-5554
EMULATOR_LOG ?= /tmp/$(AVD_NAME)-emulator.log

UPLOAD_KEYSTORE ?= $(HOME)/herdwerk-upload.p12
UPLOAD_KEY_ALIAS ?= herdwerk-upload
PLAY_CREDENTIALS ?= $(HOME)/.config/herdwerk/play-service-account.json
RELEASE_AAB := app/build/outputs/bundle/release/app-release.aab
PLAY_UPLOAD_DIR := app/build/outputs/play-upload

.DEFAULT_GOAL := help
.PHONY: help build deploy.phone emulator.create emulator.start emulator.stop test.unit test.integration publish.release

help: ## Show available targets
	@awk 'BEGIN {FS = ":.*## "} /^[a-zA-Z0-9_.-]+:.*## / {printf "  %-16s %s\n", $$1, $$2}' $(MAKEFILE_LIST)

build: ## Build the debug APK
	./gradlew :app:assembleDebug

# -r updates an installed app without uninstalling it. Set ANDROID_SERIAL to pick a phone when several are connected.
deploy.phone: build ## Build, install or update on the connected phone, and launch the app
	$(ADB) install -r $(APK)
	$(ADB) shell am start -n $(APP_ID)/.MainActivity

emulator.create: ## Install the emulator and system image, and create the virtual phone (once)
	$(SDKMANAGER) "emulator" "$(AVD_IMAGE)"
	@if $(AVDMANAGER) list avd -c | grep -qx '$(AVD_NAME)'; then \
		echo "Virtual phone $(AVD_NAME) already exists"; \
	else \
		echo no | $(AVDMANAGER) create avd -n $(AVD_NAME) -k "$(AVD_IMAGE)" -d $(AVD_DEVICE); \
	fi

# The emulator keeps running after make returns; close its window or run `make emulator.stop` to stop it.
emulator.start: ## Start the virtual phone in the background and wait until it has booted
	$(EMULATOR) -avd $(AVD_NAME) -memory $(EMULATOR_MEMORY) -gpu $(EMULATOR_GPU) $(EMULATOR_FLAGS) > $(EMULATOR_LOG) 2>&1 &
	$(ADB) -s $(EMULATOR_SERIAL) wait-for-device
	@until [ "$$($(ADB) -s $(EMULATOR_SERIAL) shell getprop sys.boot_completed 2>/dev/null | tr -d '\r')" = 1 ]; do sleep 2; done
	@echo "Emulator booted (log: $(EMULATOR_LOG))"

emulator.stop: ## Shut down the running virtual phone
	$(ADB) -s $(EMULATOR_SERIAL) emu kill

test.unit: ## Run the JVM unit tests (no device needed)
	./gradlew :app:testDebugUnitTest

# Starts a headless emulator if none is running. It stays up afterwards so repeated runs are fast.
# hide_error_dialogs stops "isn't responding" dialogs, common on a freshly booted emulator, from covering the app under test.
test.integration: ## Run the instrumented UI tests on the emulator (starts it headless if needed)
	@$(ADB) -s $(EMULATOR_SERIAL) get-state >/dev/null 2>&1 || \
		$(MAKE) emulator.start EMULATOR_FLAGS="-no-window -no-audio -no-boot-anim $(EMULATOR_FLAGS)"
	$(ADB) -s $(EMULATOR_SERIAL) shell settings put global hide_error_dialogs 1
	ANDROID_SERIAL=$(EMULATOR_SERIAL) ./gradlew :app:connectedDebugAndroidTest

# Uploads to the internal testing track. The folder is emptied first because GPP uploads every bundle in it.
publish.release: ## Build, sign, and upload the release bundle to Google Play internal testing
	@grep -E '^\s*version(Code|Name) =' app/build.gradle.kts | sed 's/^ */  /'
	@read -p "Did you increase the versionName and versionCode in build.gradle.kts? [Y/n] " answer; \
		case "$$answer" in ""|[Yy]|[Yy][Ee][Ss]) ;; *) echo "Aborted. Update app/build.gradle.kts first."; exit 1;; esac
	@test -f "$(UPLOAD_KEYSTORE)" || { echo "Upload keystore not found: $(UPLOAD_KEYSTORE)"; exit 1; }
	@test -f "$(PLAY_CREDENTIALS)" || { echo "Play API key not found: $(PLAY_CREDENTIALS)"; exit 1; }
	./gradlew :app:bundleRelease
	rm -rf $(PLAY_UPLOAD_DIR) && mkdir -p $(PLAY_UPLOAD_DIR)
	jarsigner -keystore "$(UPLOAD_KEYSTORE)" -signedjar $(PLAY_UPLOAD_DIR)/herdwerk-signed.aab $(RELEASE_AAB) $(UPLOAD_KEY_ALIAS)
	@ANDROID_PUBLISHER_CREDENTIALS="$$(cat "$(PLAY_CREDENTIALS)")" \
		./gradlew :app:publishReleaseBundle --artifact-dir $(PLAY_UPLOAD_DIR)
