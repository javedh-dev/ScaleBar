# Privacy policy

*Last updated: 20 December 2026*

ScaleBar collects no data. There is no account, no usage counting, no diagnostics, no crash reporting and no advertising.

## What stays on your Mac

- **Your settings**, such as each monitor's scale, are stored locally in the app's preferences.
- **Keyboard keys.** To bring back brightness and volume keys, ScaleBar asks for the Accessibility permission. It reacts only to those keys. No other key is read, stored or logged.
- **Display information.** ScaleBar reads your monitors' modes and talks to them over DDC/CI to set brightness and volume.

## Network requests

The only request ScaleBar makes is the update check, which is **off unless you turn it on** (**Check for updates automatically**, or **Check Now**). It asks the public GitHub releases API whether a newer version exists, so GitHub sees your IP address as it would for any web request, under [GitHub's privacy statement](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement). ScaleBar sends no identifier of its own, and never downloads or installs anything by itself.

## Older versions

Versions up to 1.3.0 sent a daily anonymous count and, if allowed, diagnostics to a server run by the developer. Updating stops this. Events already received are deleted 365 days after they arrived.

## Homebrew and downloads

If you install through Homebrew or from GitHub Releases, those services handle the download under their own policies.

## Changes and contact

If this policy changes, the new version is published here with a new date. Questions: [open an issue](https://github.com/javedh-dev/ScaleBar/issues).
