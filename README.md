<div align="center">
  <img src="Mukage/Assets.xcassets/AppIcon.appiconset/icon_512x512@2x.png" width="140" alt="Mukage app icon" />
  <h1>Mukage 無影</h1>
  <p>A minimal macOS menubar icon hider.<br />
  <em>Mukage</em> (無影) means “no shadow”: your menubar icons disappear without a trace.</p>
</div>

## How it works

Mukage adds a single status item, the **Toggle** (a chevron). The Toggle is also the divider: while **Collapsed**, every menubar icon to its left is hidden and everything to its right stays visible. Left-click the Toggle to expand or collapse.

While **Expanded** all icons are visible; Mukage returns to Collapsed after 10 seconds. Hold `⌘` to keep them visible (the timer resets when you let go). Drag an icon with `⌘` held to move it left or right of the Toggle and choose whether it gets hidden. Right-click the Toggle for **Launch at Login**, **About** and **Quit**.

Hiding is native: Mukage reads the menubar layout through the Accessibility API to learn which apps have icons to the right of the Toggle, then holds a macOS 27 visibility assertion that allows those apps and the Toggle. If any step fails, Mukage stays Expanded and no icon disappears.

## Requirements

- macOS 27.2+
- Xcode 27+
- [`just`](https://github.com/casey/just)

Mukage needs **Accessibility** access (System Settings › Privacy & Security › Accessibility) to read the menubar layout. Without it the Toggle still switches state, but icons are not hidden.

Mukage must live in `/Applications`, because macOS 27 only keeps an app's own Toggle visible under a menubar visibility assertion when it runs from there. Debug installs as `/Applications/MukageDev.app` and Release as `/Applications/Mukage.app`, so they can run side-by-side.

## Commands

```sh
just build         # build Debug
just install-dev   # build Debug and copy it to /Applications/MukageDev.app
just run           # build, install and launch /Applications/MukageDev.app
just build-release # build Release
just install       # build Release and copy it to /Applications/Mukage.app
just run-release   # build, install and launch /Applications/Mukage.app
just clean         # remove ./build
```

All builds use `-derivedDataPath ./build`, so nothing is written outside the project.

## Code signing

Builds are ad-hoc signed by default (`CODE_SIGN_IDENTITY = -`), so a fresh clone builds without a certificate. The Accessibility grant is tied to the code signature, so an ad-hoc build loses the grant on every rebuild.

To keep the grant, sign with a local self-signed certificate: copy `Config/Debug.local.xcconfig.example` to `Config/Debug.local.xcconfig` (and `Config/Release.local.xcconfig.example` to `Config/Release.local.xcconfig`) and set `CODE_SIGN_IDENTITY` to the certificate's Common Name — `Mukage Dev` and `Mukage Production` by default. Those files are gitignored.

## Saved preferences

Mukage stores no `UserDefaults` preferences of its own — **Launch at Login** is managed by macOS via `SMAppService`, and on macOS 27 menubar icon order is persisted by the system (`MenuBarAgent`) rather than in the app's plist. Because nothing writes to `com.zzacong.Mukage` or `com.zzacong.Mukage.dev`, `defaults read` will report `Domain ... not found`.

To change or reset where the Toggle sits in the menubar, `⌘`-drag it or use **System Settings › Menu Bar**.
