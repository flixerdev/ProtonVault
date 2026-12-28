# ProtonVault 2.0.0 — Community Presets

I started ProtonVault because I'd get a game running well on my Mac, try a different runner a few days later and forget which settings I'd changed. Saving a preset solved that for me. With 2.0, you can share that preset with someone who's trying to get the same game running.

Thanks to everyone who tried the Community Presets beta. It's now part of the stable release.

## Apply your settings with one click

Say you’ve been testing a game with DXMT and want to go back to your D3DMetal preset. Quit Steam and click **Apply Preset**. The confirmation shows what’s about to change. Once you confirm, ProtonVault restores both the compatibility tool and the launch options in one go.

You can still copy the launch string on its own. If you’re experimenting, use **Capture Current** to save a second preset before switching.

## Finding and sharing a preset

Open **Community Presets** and sign in with Steam. Search for your game, then narrow the results by chip or graphics backend. If you're still deciding between two setups, bookmark them and come back to them under **Saved**.

To share one of your own, right-click a saved preset and choose **Share to Community**. You can include the supported NotProton settings, your reported FPS and any fixes that helped. Check your notes and links before posting. The structured configuration leaves out custom commands, arguments, file paths and credentials.

Choose **Import preset** to make an editable local copy. Some older posts only have reported settings, so you'll see **Create from reported settings** instead. Review the settings and choose a runner you have installed. Importing alone won't change anything in Steam.

FPS numbers come from the person who shared the preset. The same game can run quite differently on another Mac. Check any external links before using them.

## What's changed since the beta

- **Stay signed in on this Mac** is optional and starts off. If you turn it on, ProtonVault saves its session token in private local app data. Other software running under your macOS account may be able to read it. Leave it off on a shared Mac. Sessions expire after seven days, and signing out removes the local copy.
- **Settings** now shows your Community account separately from the Steam account you use for local games. You can skip sign-in during setup and still use your local presets offline.
- **All Presets** puts your saved configurations in one place. Pin favorites, hide games without losing their presets and export a backup from Settings. **Activity** shows recent changes.
- The **menu bar** gives you quick access to recent games, favorites and saved launch options. You can also open a game in ProtonVault to check its configuration before launching it.
- **Preset cards** now show whether your saved settings match Steam. Expand a card to check the details. I also fixed cases where the graphics backend and reduced x87 precision showed up as unknown.
- I've made the sidebar and preset cards more compact, cleaned up the light and dark themes and shortened the transitions. The app respects Reduce Motion. Press **⌘K** to find a game, preset or action.

## Before you apply a preset

Check the account and game in the confirmation window, especially if you use more than one Steam account. ProtonVault checks that the settings still match the preview, backs up affected files and verifies the changes. A runner change may still require a manual prefix rebuild. The app leaves global runner defaults alone.

## Installing 2.0

Download **ProtonVault-2.0.0-arm64.dmg** and drag ProtonVault into Applications. Your local presets live separately from the app. This build is for Apple Silicon Macs on macOS 13 or later. It's ad-hoc signed and hasn't been notarized, so macOS may show a security warning.

I tested on an M4 Mac running macOS 27.2. The extended suite passed 93 Swift tests and 10 Python tests. I skipped the one test that writes to real Steam settings. I also checked sign-in, session restoration after a restart and a fresh rebuild, and sign-out. The installer passed its checksum and signature checks.

Community needs an internet connection. Likes, download counts and self-service moderation aren't available yet. If you run into trouble, please [open an issue](https://github.com/flixerdev/ProtonVault/issues) with your Mac model, macOS version, NotProton version and the game. Leave out credentials and private launch options.

Thanks to [Braden (@bmbowdish)](https://github.com/bmbowdish) for catching the preset summary bugs and contributing the hidden-games feature in [PR #1](https://github.com/flixerdev/ProtonVault/pull/1).
