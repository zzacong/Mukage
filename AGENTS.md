# AGENTS.md

## Domain

Terms live in `GLOSSARY.md`. Use its vocabulary; don't invent synonyms.

## Build & Run

Use the `justfile`; run `just` to list recipes.

- `just build` / `just build-release` — Debug and Release builds.
- `just run` / `just run-release` — build and launch.
- `just install` — build Release and copy to `/Applications`.
- `just clean` — remove `./DerivedData`.

Never call `xcodebuild` without `-derivedDataPath ./DerivedData`: all build artifacts must stay inside the workspace.

## Project

- macOS 27.2+ target, Xcode 27, SwiftUI.
- Menubar-only `LSUIElement` app: no Dock icon, no main window.
- Debug builds use bundle ID `com.zzacong.Mukage.dev` and icon `AppIconDev`, so they can live alongside an installed Release build. Release uses `com.zzacong.Mukage` and `AppIcon`.
