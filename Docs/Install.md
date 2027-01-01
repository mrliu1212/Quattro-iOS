# Install Lingora on your iPhone

[Back to Lingora](../README.md) · [中文安装说明](Guide.zh-Hans.md) · [Developer setup](Development.md)

## On your Mac

1. Install [Xcode from the Mac App Store](https://apps.apple.com/app/xcode/id497799835) and open it once. Use version 26 or later with support for your iPhone’s iOS version. Install iOS components if prompted.
2. [Download the complete project ZIP](https://github.com/mrliu1212/Lingora-iOS/archive/refs/heads/main.zip). Open it in Finder if your browser hasn’t already unpacked it.
3. In **Lingora-iOS-main**, double-click **`Quattro.xcodeproj`**. Quattro is the original project name. Keep the other files beside it. Xcode automatically prepares the dictionary.

**Just trying it out?** Choose **Quattro** and an iPhone simulator in the top toolbar, then press **⌘R**. If no simulator is available, install an iOS simulator runtime in Xcode Settings. You can skip the rest of this guide.

## On your iPhone

You need an iPhone running **iOS 18 or later**, a cable and your Apple Account. The ZIP is source code and needs Xcode on a Mac. No paid developer membership is required to test your own build.

1. **Connect and pair.** Unlock your iPhone, connect it to the Mac and tap **Trust** if prompted. If required, turn on **Settings → Privacy & Security → Developer Mode** on the phone and follow the restart prompts. [Apple’s Developer Mode guide](https://developer.apple.com/documentation/xcode/enabling-developer-mode-on-a-device)
2. **Sign in once.** In **Xcode → Settings → Accounts** (or **Apple Accounts**), add your Apple Account. In the top toolbar choose **Quattro** and your iPhone.
3. **Set up signing.** Click the blue **Quattro** project in the left sidebar, then **TARGETS → Quattro → Signing & Capabilities**. Enable **Automatically manage signing**. Select your **Personal Team**. For a first install, replace the example Bundle Identifier with a unique one such as `com.yourhandle.lingora`, changing `yourhandle` to your own name. For an update, reuse your original identifier and team.
4. **Press ⌘R** or click ▶. Wait for Lingora to open. If prompted to trust the developer, confirm your own identity under **Settings → General → VPN & Device Management**. [Apple’s run guide](https://developer.apple.com/documentation/xcode/running-your-app-in-simulator-or-on-a-device)

Open **Search** (查词) and try **quiero**. You should see **querer**. To switch to English, open **设置 → 界面语言 → English**. AI and system translation packs are optional. The dictionary needs no API key or additional download.

## Renew or update

Free Personal Team profiles expire after seven days. Reconnect the phone and run the same project in Xcode to refresh the installation. Keep your original team and bundle identifier, and leave the installed app in place to retain local data. [Apple’s provisioning limits](https://developer.apple.com/help/account/basics/about-your-developer-account/)

For renewal alone, reopen the same project and press **⌘R**. For a new version, unpack the latest ZIP into a fresh folder and reuse the same signing values. Each friend should sign a personal build with their own account.

## When something goes wrong

| Symptom | Check |
| --- | --- |
| The phone is missing | Unlock it, pair in Xcode, check Developer Mode and confirm Xcode supports its iOS version. |
| Identifier unavailable | Choose a unique ID on the first install. For an update, first verify the original team and signing settings. |
| A database fails verification | Check that the three complete archives and all three Atlas segments in `Data/` were downloaded intact. Download a fresh copy if a checksum fails. |
| AI is unavailable | Check the device, iOS version, Apple Intelligence availability, language and model download. Bundled lookups still work. |
| News displays an offline exercise | Check the news switch, connection and selected interests. Some feeds have no qualifying item for the current local day. |
