# ProtonVault 1.1.0-beta.1 — Community Presets

Hey everyone, hope you had a great Christmas!

I've been working on this update for a while, and I'm finally ready to share the first beta of Community Presets. The idea is pretty simple: if you've found a configuration that works well for a game on your Mac, you can now share it so someone else doesn't have to figure everything out from scratch.

### What's new

- Browse and share community presets by game, Apple Silicon chip and graphics backend.
- Sign in with Steam, save posts locally and share your reported FPS, settings and helpful fixes or mods.
- Import shared settings into your own editable preset. You can also create a starting point from older posts that only contain reported settings.
- A new first-launch setup, improved workspace navigation, favorites, a menu-bar shortcut, and local preset backup/import.
- You can now hide games from your library without losing their presets. Changed the backend and reduced x87 precision summary logic so they no longer show "Unknown" when the correct value is known.
- Various fixes and improvements to preset summaries, artwork and settings.

A special thanks to [Braden (@bmbowdish)](https://github.com/bmbowdish) for pointing out the summary bugs and contributing the hidden-games feature in [PR #1](https://github.com/flixerdev/ProtonVault/pull/1). I reviewed the changes, improved the logic in a few places and integrated them into this update. Really appreciate the help!

### A quick note before installing

This is **a beta**, not a stable release. Community Presets is new, so there may be bugs or features that are still missing. Likes, download statistics, automatic updates and self-service community moderation aren't finished yet. If you run into an issue, please let me know through GitHub (don't include credentials or private launch options).

Shared settings and mod links are user-submitted and unverified. Importing creates a local copy for you to review; it doesn't apply settings in Steam or run commands. As before, completely quit Steam before changing compatibility tools. If live capture is unavailable, quit Steam and refresh to read the saved configuration.

I've tested the build on my Apple Silicon Mac, including 73 native tests, 10 legacy Python tests and 8 API tests. Live Steam debugging and testing across other Macs remain areas for more feedback.

Download the ARM64 DMG below and drag ProtonVault into Applications. Your existing local presets are preserved. The app is ad-hoc signed, not notarized. The previous stable release, [1.0.0](https://github.com/flixerdev/ProtonVault/releases/tag/v1.0.0), is still available if you prefer to wait.

Thanks for the support, and happy gaming!
