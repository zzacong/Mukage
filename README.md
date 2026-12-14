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
just clean        # remove ./DerivedData
```

All builds use `-derivedDataPath ./DerivedData`, so nothing is written outside the project.
