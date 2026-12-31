<div align="center">

<img src="docs/images/app-icon.png" width="128" alt="ProtonVault app icon">

# ProtonVault

**Save a working Steam setup, compare Mac gaming reports and switch runners with confidence.**

<img src="docs/images/readme.png" width="100%" alt="ProtonVault community catalog with MacGamingDB reports for over 1,000 games">

ProtonVault keeps your [NotProton](https://github.com/NotProtonNot/NotProton) runner and launch options together in a preset for each game. Local presets work offline without a Community account.

[![macOS](https://img.shields.io/badge/macOS-13%2B-111827?style=flat-square&logo=apple&logoColor=white)](#getting-started)
[![SwiftUI](https://img.shields.io/badge/SwiftUI-Native-0A84FF?style=flat-square&logo=swift&logoColor=white)](#features)
[![Release](https://img.shields.io/badge/Release-2.1.0-0A84FF?style=flat-square)](https://github.com/flixerdev/ProtonVault/releases/tag/v2.1.0)
[![License](https://img.shields.io/badge/License-GPL--3.0-64748B?style=flat-square)](LICENSE)

[Download for Apple Silicon](https://github.com/flixerdev/ProtonVault/releases/tag/v2.1.0) · [Release notes](RELEASE_NOTES.md) · [Getting started](#getting-started) · [Roadmap](#roadmap) · [Report an issue](https://github.com/flixerdev/ProtonVault/issues)

</div>

---

## Save a working setup before you experiment

![ProtonVault library](docs/images/05-library.png)

I used to switch the runner in Steam, then copy and paste the launch options by hand. Now I can quit Steam, click **Apply Preset** and review both changes together. Once I confirm, ProtonVault restores the compatibility tool and the full launch string for that game.

Before switching from D3DMetal to DXMT, choose **Capture Current** and name your preset. Open **Configuration** to check what Steam is using. The preset card tells you when the settings match, when the launch options differ and when the runner defaults need a closer look.

## Community Presets in ProtonVault 2.1

Say you've finally got a game running smoothly with DXMT. A friend asks what you changed. Instead of sending screenshots of every setting, right-click your saved preset and choose **Share to Community**.

Sign in with Steam, open **Community Presets** and select **Discover**. Search the MacGamingDB catalog by game title. Compare Apple chips, memory, resolution, graphics settings and reported FPS for Native, CrossOver and Parallels setups. The catalog includes games with poor compatibility. You need your own copy of each game.

![Community catalog](docs/images/01-community.png)

![Hardware reports](docs/images/02-profile.png)

![Detailed compatibility report](docs/images/03-report.png)

CrossOver reports with a supported graphics backend can start a preset. Choose your local runner and any missing settings before saving. Native and Parallels reports are for reference. Use the bookmark icon to keep a report in **Saved**. Select the filled icon again to remove it.

*Players report these frame rates. Compare the chip, memory and graphics settings before drawing conclusions about your Mac.*

When you share a preset, you choose whether to include the supported NotProton settings and compatibility tool. ProtonVault leaves custom launch commands, arguments, executable references, paths and credentials out of the structured configuration. Check your notes and links before posting.

Open a post and choose **Import preset**. For older posts, choose **Create from reported settings**. Either way, you get a local copy you can edit before saving. If you’re missing a runner, pick one you have installed. Importing a preset leaves your Steam configuration alone.

![Preset import with explicit configuration choices](docs/images/04-import.png)

Community configurations and external links are user-submitted. Check each report before applying settings. Signed-in views, saved imports and bookmarks are associated with your ProtonVault account. Counts represent distinct accounts per preset and activity type. Signing out ends the session and retains activity. Removing a bookmark subtracts your save from the total.

---

### Steam sign-in & privacy

Steam sign-in is only used to verify your identity for Community Presets. It uses Steam's official OpenID login and does not grant ProtonVault permission to control your Steam account.

- Your password and Steam Guard codes are entered only on Steam's official website, never in ProtonVault.
- The server receives your SteamID64 for verification and stores a keyed hash of it as your ProtonVault identity, along with your Steam display name and avatar URL when available.
- ProtonVault does not receive your Steam session cookies or gain access to private messages, purchases, payment details or private library data through sign-in.
- **Stay signed in on this Mac** is off by default in Community Presets and setup. Enabling it stores the ProtonVault session token in owner-only local application data. Other software running as your macOS user may access it. Leave it off on shared or untrusted Macs.
- Settings shows the Community account separately from the local Steam library account. Use the Community account menu to sign out and revoke the session. A successful sign-out removes the local copy. If the server is temporarily unavailable during restoration, you can retry in Community Presets. Local presets remain available.
- ProtonVault uses its own session tokens, which expire after seven days. Community configurations and notes are shared when you choose to publish them.

Signing in is optional for local preset management. The existing local Steam integration reads configuration files on your Mac separately from online authentication. This release has not undergone an independent security audit.

---

## Why ProtonVault?

I made ProtonVault because I kept changing NotProton settings while testing games and wanted an easy way to save a working setup before trying something else.

You can keep separate presets for DXMT, D3DMetal, FEX or Rosetta, save the full launch-options string and come back to it later. ProtonVault manages those settings for you. The game and runner handle rendering.

## A closer look

### Your library

The Library shows your installed games, recent titles and saved preset counts. If you keep coming back to the same game, right-click it in the sidebar and add it to Favorites.

![Library overview](docs/images/promo-library.png)

### Per-game presets

Save working configurations and see the emulator and graphics backend at a glance. Choose **Apply Preset** to review and confirm changes to Steam, or copy launch options for manual use.

![Saved per-game presets](docs/images/06-presets.png)

### Navigation and appearance

If you need the extra room, press `⌘\` to collapse it to icons. You can also hide a game and keep its presets. **All Presets** shows everything you’ve saved, and **Settings** lets you export a backup or switch between light and dark mode. The app respects Reduce Motion.

![Light appearance — earlier interface capture](docs/images/community-light.jpg)

### Quick Search

Press **⌘K** to find a game, preset or action. You can also use the ProtonVault menu bar icon to open a recent game, jump to a favorite or copy launch options without opening the main window.

![Quick Search — earlier interface capture](docs/images/quick-search.jpg)

## Compare reports and build a preset

<table>
<tr><td width="50%"><img src="docs/images/promo-hardware.png" alt="Compare hardware reports"></td><td width="50%"><img src="docs/images/promo-compatibility.png" alt="Compatibility and play methods"></td></tr>
<tr><td><img src="docs/images/promo-reports.png" alt="Explore detailed reports"></td><td><img src="docs/images/promo-import.png" alt="Import a report as a preset"></td></tr>
</table>

![Save configurations for later](docs/images/promo-saved.png)

<details>
<summary>Additional launch artwork</summary>

![Launch campaign](docs/images/promo-launch.png)

<table><tr><td width="50%"><img src="docs/images/promo-social.png" alt="Portrait launch artwork"></td><td width="50%"><img src="docs/images/promo-square.png" alt="Square launch artwork"></td></tr></table>

</details>

## Features

| Feature | What you can do |
| :--- | :--- |
| **Game library** | Automatically discover installed Steam games and browse them in a searchable native sidebar. |
| **Multiple presets** | Capture, name, edit and restore separate configurations for each game. |
| **NotProton integration** | Install the optional compatibility marker and manage enabled games in Integration. |
| **Portable configurations** | Import and export JSON presets, including complete launch options. |
| **Native macOS** | SwiftUI interface, midnight-blue dark theme, light appearance and local Steam artwork where available. |
| **Quick Search** | Find games, presets and actions with ⌘K. |
| **Preset editor** | Visual controls for recognized launch options, with raw editing available for advanced configurations. |
| **Game information** | Steam store details and review summaries when available. |
| **Live configuration capture** | Read current Steam settings through the existing local debugging interface when available; verify game and account identity. |
| **Launch options** | Copy the complete string manually or review it in the Apply Preset confirmation. |
| **Apply Preset** | Restore the compatibility tool and launch options together. Quit Steam first and confirm the preview. |
| **Prefix safety** | Read NotProton rebuild status when available; never rebuild or delete a prefix automatically. |
| **Account selection** | Recognizable Steam display/login names with internal numeric identity. |
| **Game notes** | Keep personal notes for each game on your Mac, separate from exported presets. |
| **Activity** | Look back at recent preset changes and imports. |
| **Community presets** | Browse MacGamingDB reports and sign in with Steam to share configuration notes and supported settings; import as editable local presets. |
| **Local by default** | No account registration or online service required for local preset management. |

### One game. Different configurations.

Here’s how I’d keep two backends handy for the same game:

| Preset | Example launch options |
| :--- | :--- |
| DXMT | `CX_GRAPHICS_BACKEND=dxmt %command%` |
| D3DMetal | `CX_GRAPHICS_BACKEND=d3dmetal %command%` |
| Experimental | Your own custom arguments and environment variables |

These are illustrative configurations, not tested performance recommendations.

## Getting started

> [!NOTE]
> ProtonVault is built for Apple Silicon Macs. Downloaded builds are ad-hoc signed, not notarized, and may trigger Gatekeeper warnings.

1. Download the [ARM64 DMG](https://github.com/flixerdev/ProtonVault/releases/download/v2.1.0/ProtonVault-2.1.0-arm64.dmg) and its [matching SHA-256 checksum](https://github.com/flixerdev/ProtonVault/releases/download/v2.1.0/ProtonVault-2.1.0-arm64.dmg.sha256).
2. Verify the download against the checksum. Open the DMG and drag ProtonVault into Applications.
3. Open ProtonVault. If you want the optional plugin, install it from **Integration** and restart Steam.
4. Select a game, click **Capture Current**, and save your preset. If Steam is open and live capture is unavailable, quit Steam and refresh to read the last saved configuration.
5. To restore a preset, quit Steam completely and choose **Apply Preset**. Review the selected account, game, compatibility tool and launch options. Confirm the changes, then reopen Steam and check NotProton for any required prefix rebuild.

No Python, browser server or Terminal is required to use the packaged native app.

## Share presets with friends

Found a setup that works well? Export your preset as a JSON file and send it to a friend. They can import it into ProtonVault for the same game and reuse your launch options and compatibility-tool settings without configuring everything from scratch.

Both players need the relevant game and compatible tools installed. Review the JSON before sharing, since launch options can contain personal paths or credentials.

## What gets saved?

| Field | Details |
| :--- | :--- |
| Launch options | Complete, unchanged string, including custom arguments and future NotProton options. |
| Compatibility tool | Existing per-game Steam tool mapping, when available. |
| Custom executable | Optional filename metadata; executable binaries are not included or restored. |
| Preset metadata | Name, game, Steam AppID and unique preset ID. |

ProtonVault preserves launch options verbatim rather than hard-coding every possible NotProton setting. It does not inject a HUD, change rendering itself or add a resolution setting.

## Testing

- Build 8 passed 100 native tests, one isolated GUI smoke test, 29 API tests and 10 Python tests. Six opt-in Steam and network checks were skipped.
- The ARM64 DMG passed checksum and signature verification. The packaged app launched with both runner logos available.
- Bookmark removal and account isolation passed on isolated MariaDB. A manual restart confirmed that the Community session and remaining bookmarks persisted.
- Preset restoration and rollback passed on fixture files. A reversible live launch-options Apply/capture/restore check passed on Aragami with Steam closed and the original settings restored byte-for-byte; the runner was unchanged. Fresh Steam sign-in and full live runner switching have not been independently verified.

**Known limitations:** prefix-status requests may time out; live capture requires Steam's existing loopback debugging interface. Tool changes are offline only. A dedicated Steam sidebar, automatic prefix rebuilding, gameplay verification after switching, online likes, automatic updates and notarization are not included. Community access depends on the API being enabled; local presets work offline. Other macOS versions and chips have not been independently tested. The macOS 13+ deployment target is not a guarantee of compatibility with every release.

## Roadmap

| Feature | Status |
| :--- | :--- |
| Native preset manager | Implemented |
| One-click plugin installation | Implemented |
| Import and export | Implemented |
| Native branding and adaptive appearance | Implemented |
| Visual preset editor and Quick Search | Implemented |
| Favorites and preset comparison | Implemented |
| Community Presets | Available in 2.1 |
| Live switching while Steam is open | Under consideration |
| Notarized public distribution | Planned |

## Safety and compatibility

> [!IMPORTANT]
> Quit Steam completely before applying a preset. **Apply Preset** writes the saved compatibility tool and launch options after confirmation. Review imported strings carefully because they can contain commands, private paths or credentials. ProtonVault never rebuilds prefixes automatically.

ProtonVault checks that the saved runner is installed, verifies the preview against the current configuration and backs up affected files before writing. It can add a missing per-game mapping for an installed runner. Capture, save, import and export do not modify Steam settings. The NotProton plugin is a marker, not a live preset switcher or a dedicated Steam Properties tab.

<details>
<summary><b>Local storage and configuration paths</b></summary>

- Optional Community session: `~/Library/Application Support/ProtonVault Community Session/session`
- Native presets: `~/Library/Application Support/ProtonVault/native-presets.json`
- Legacy presets: `~/Library/Application Support/ProtonVault/presets/`
- Steam launch options: selected user's `userdata/<user>/config/localconfig.vdf`
- Compatibility mappings: `Steam/config/config.vdf`

Native and legacy presets currently use separate storage with no automatic migration. The separate executable filename field is path-free, but raw launch options can still contain absolute paths.

</details>

## Development

Build locally using the macOS Swift/Xcode toolchain:

```bash
git clone https://github.com/flixerdev/ProtonVault.git
cd ProtonVault
bash native/build-app.sh
open native/dist/ProtonVault.app
```

The build produces a native app and distribution ZIP in `native/dist/`. Run `bash native/build-dmg.sh` to create the drag-and-drop DMG. The macOS icon is generated from the [P brand mark](native/branding/protonvault-mark.svg).

<details>
<summary><b>Legacy Python manager and tests</b></summary>

The original browser and CLI manager remains available for development. It requires Python 3.10+.

```bash
python3 -m unittest discover -s tests -v
python3 -m protonvault
```

Open `http://127.0.0.1:8765` while the local server is running. The legacy test suite covers VDF parsing, preset storage and backup behavior; it does not verify the SwiftUI interface.

Manual plugin installation: `sh ./install-plugin.sh`.

</details>

See [Release notes](RELEASE_NOTES.md), [Architecture](docs/ARCHITECTURE.md) and [Brand guidelines](native/branding/README.md) for additional technical details.

---

## Star History

[![GitHub stars](https://img.shields.io/github/stars/flixerdev/ProtonVault?style=flat-square)](https://github.com/flixerdev/ProtonVault/stargazers)

<a href="https://www.star-history.com/#flixerdev/ProtonVault&Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=flixerdev/ProtonVault&amp;type=Date&amp;theme=dark">
    <img alt="GitHub star history for ProtonVault" src="https://api.star-history.com/svg?repos=flixerdev/ProtonVault&amp;type=Date">
  </picture>
</a>

## License

ProtonVault is licensed under [GNU GPL-3.0-only](LICENSE). Contributions are welcome through issues and pull requests. You may use, study, modify and redistribute the code under the GPL, including its source-disclosure and copyright-notice requirements.

Official releases are published by flixerdev in this repository. Independent forks must not imply that they are official releases.

Versions previously released under MIT retain their original license permissions.

Copyright (c) 2026 flixerdev.

<div align="center">

Independent project. Not affiliated with Valve, NotProton or CodeWeavers.

</div>
