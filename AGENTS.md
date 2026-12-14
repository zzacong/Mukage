# AGENTS.md

## Domain

Terms live in `GLOSSARY.md`. Use its vocabulary; don't invent synonyms.

## Build & Run

Use the `justfile`; run `just` to list recipes.

- `just build` / `just build-release` — Debug and Release builds.
- `just run` — build Debug and launch it from `./build`.
- `just install` — build Release and copy it to `/Applications`; `just run-release` also launches it.
- `just clean` — remove `./build`.

Never call `xcodebuild` without `-derivedDataPath ./build`: all build artifacts must stay inside the workspace.

## Project

- macOS 27.2+ target, Xcode 27, SwiftUI.
- Menubar-only `LSUIElement` app: no Dock icon, no main window.
- Debug builds use bundle ID `com.zzacong.Mukage.dev` and icon `AppIconDev`; Release uses `com.zzacong.Mukage` and `AppIcon`. Both products are named `Mukage.app` and live in different configuration folders.
- macOS 27 only honors menubar visibility assertions for apps in `/Applications`, so Release must be installed there (`just install` / `just run-release`). Debug runs from `./build` and refuses to collapse so it never hides its own Toggle.
- App Sandbox is off: the sandbox blocks the Accessibility mach-lookup needed to read the menubar layout.
- Signing identity lives only in the per-configuration `Config/*.xcconfig`, never in the project build settings, because a target-level `CODE_SIGN_IDENTITY` would shadow the gitignored `Config/*.local.xcconfig` override.
