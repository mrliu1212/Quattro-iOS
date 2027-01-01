# Run Lingora on an iPhone

The app appears as Lingora on your phone. The repository is Lingora-iOS. The Xcode project and scheme keep the original Quattro name.

[Overview](../README.md) · [中文安装与使用](Guide.zh-Hans.md) · [Making changes](Development.md)

## Before you start

Use a Mac with Xcode 26 or newer and an iPhone running iOS 18 or later. Pick an Xcode release that supports your phone's OS. A simulator can run the dictionary without device signing. The optional Apple Intelligence tutor requires a compatible iPhone with a working on-device model.

[Download the ZIP](https://github.com/mrliu1212/Lingora-iOS/archive/refs/heads/main.zip) and extract it, or clone the project for easier updates.

```sh
git clone https://github.com/mrliu1212/Lingora-iOS.git
cd Lingora-iOS
open Quattro.xcodeproj
```

Keep the entire folder together. The project includes the words, verbs, artwork and Swift sources. Xcode runs [a local build step](../Scripts/restore-data.sh) to unpack and verify the data. A ZIP of the source cannot be installed by tapping it on an iPhone.

## First install

1. In **Xcode → Settings → Accounts**, add your Apple Account. A free **Personal Team** can sign your own test build. [Apple account guide](https://developer.apple.com/help/account/basics/about-your-developer-account/)
2. Connect your iPhone to the Mac. Unlock it and approve the trust prompt on the phone if it appears. Let Xcode finish pairing. Enable **Settings → Privacy & Security → Developer Mode** on the phone if requested. Follow the restart and confirmation prompts. [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
3. In the navigator select the blue **Quattro** project, then **TARGETS → Quattro → Signing & Capabilities**. Enable automatic signing. Choose your team. Replace the bundle identifier with a unique value you control, for example `com.yourhandle.quattro`. Apply the same identifier to Debug and Release.
4. Choose **Quattro** and your iPhone in the toolbar. Press **⌘R** and wait for the first build. Xcode will install and open the app. If iOS asks you to trust the developer, use **Settings → General → VPN & Device Management** and confirm only your own identity. [Apple’s run guide](https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device)
5. Search for `quiero` and check for `querer`. In **设置 → 离线资源** check your language packs, voices and model availability while connected. Enable the languages you plan to use before going offline.

**For contributors** use the private configuration below in place of editing the project in step 3. This keeps local signing changes out of commits.

```sh
cp -n Config/Local.xcconfig.example Config/Local.xcconfig
open -e Config/Local.xcconfig
```

Set `QUATTRO_APP_ID` to your unique bundle ID. Uncomment `DEVELOPMENT_TEAM[sdk=iphoneos*]` and replace the example with your team ID. The project imports this file when present. Keep the same two values for each update.

## Renew or update

Free Personal Team profiles expire after seven days. Reconnect the phone and run the same project in Xcode to refresh the installation. Keep your original team and bundle identifier, and leave the installed app in place to retain local data. [Apple’s provisioning limits](https://developer.apple.com/help/account/basics/about-your-developer-account/)

If you cloned the repository and used the local signing file, run `git pull --ff-only` from a clean working tree before rebuilding. If you downloaded a ZIP, unpack the new version into a fresh folder and reuse the same signing values. Each friend should sign a personal build with their own account.

## When something goes wrong

| Symptom | Check |
| --- | --- |
| The phone is missing | Unlock it, pair in Xcode, check Developer Mode and confirm Xcode supports its iOS version. |
| Identifier unavailable | Choose a unique ID on the first install. For an update, first verify the original team and signing settings. |
| A database fails verification | Check that both complete archives and all three Atlas segments in `Data/` were downloaded intact. Download a fresh copy if a checksum fails. |
| AI is unavailable | Check the device, iOS version, Apple Intelligence availability, language and model download. Bundled lookups still work. |
| News displays an offline exercise | Check the news switch, connection and selected interests. Some feeds have no qualifying item for the current local day. |
