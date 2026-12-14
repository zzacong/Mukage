# Mukage 無影

A minimal macOS menubar icon hider. *Mukage* (無影) means "no shadow": your menubar icons disappear without a trace.

## How it works

Mukage adds two status items to the menubar:

- **Toggle** — the always-visible chevron. Left-click it to expand or collapse.
- **Separator** — sits to the left of the Toggle. While **Collapsed** it grows wide and pushes every icon to its left off-screen; while **Expanded** it shrinks to a subtle vertical line.

So icons to the left of the Separator are hidden by default, and **Expanded** reveals them for 10 seconds before collapsing again. Hold `⌘` to keep them visible (the timer resets when you let go).

Drag an icon with `⌘` held to move it left or right of the Separator and choose whether it gets hidden. Right-click the Toggle for **Launch at Login**, **About** and **Quit**.

## Requirements

- macOS 27.2+
- Xcode 27+
- [`just`](https://github.com/casey/just)

## Commands

```sh
just build        # build Debug
just run          # build Debug and launch
just run-release  # build Release and launch
just install      # build Release and copy to /Applications
just clean        # remove ./build
```

All builds use `-derivedDataPath ./build`, so nothing is written outside the project.

## Saved preferences

Mukage is sandboxed, so its preferences are not in `~/Library/Preferences`.
`defaults read com.zzacong.Mukage.dev` prints `Domain 'com.zzacong.Mukage.dev' not found`
even while the app is running; point `defaults` at the container plist instead.

```sh
# Release
defaults read ~/Library/Containers/com.zzacong.Mukage/Data/Library/Preferences/com.zzacong.Mukage.plist

# Debug
defaults read ~/Library/Containers/com.zzacong.Mukage.dev/Data/Library/Preferences/com.zzacong.Mukage.dev.plist
```

Until something is saved the Debug plist does not exist and `defaults read` reports
`Domain '...com.zzacong.Mukage.dev.plist' not found`. The only state Mukage can save
is menubar item placement: its status items are named `Mukage.Toggle` and
`Mukage.Separator`, and AppKit persists them as `NSStatusItem Preferred Position
Mukage.Toggle` and `NSStatusItem Preferred Position Mukage.Separator`.

Quit Mukage first, then reset the saved state by deleting the file:

```sh
defaults delete ~/Library/Containers/com.zzacong.Mukage.dev/Data/Library/Preferences/com.zzacong.Mukage.dev.plist
defaults delete ~/Library/Containers/com.zzacong.Mukage/Data/Library/Preferences/com.zzacong.Mukage.plist
```

On macOS 26+ the system owns menubar layout, so the authoritative fix for a Toggle
or Separator that sits in the wrong place is System Settings › Menu Bar.
