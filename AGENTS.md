# AGENTS.md

## Domain

Terms live in `GLOSSARY.md`. Use its vocabulary; don't invent synonyms.

## Build & Run

Use the `justfile`; run `just` to list recipes.

- `just build` / `just build-release` — Debug and Release builds.
- `just install-dev` — build Debug and copy it to `/Applications/MukageDev.app`; `just run` also launches it.
- `just install` — build Release and copy it to `/Applications/Mukage.app`; `just run-release` also launches it.
- `just clean` — remove `./build`.

Never call `xcodebuild` without `-derivedDataPath ./build`: all build artifacts must stay inside the workspace.

## Project

- macOS 27.2+ target, Xcode 27, SwiftUI.
- Menubar-only `LSUIElement` app: no Dock icon, no main window.
- Debug builds as `MukageDev.app` (`com.zzacong.Mukage.dev`, `AppIconDev`); Release builds as `Mukage.app` (`com.zzacong.Mukage`, `AppIcon`), so both live side-by-side in `/Applications`.
- macOS 27 only keeps an app's own Toggle visible under a menubar visibility assertion when run from `/Applications`, so both `just run` and `just run-release` install into `/Applications` before launching.
- App Sandbox is off: the sandbox blocks the Accessibility mach-lookup needed to read the menubar layout.
- Signing identity lives only in the per-configuration `Config/*.xcconfig`, never in the project build settings, because a target-level `CODE_SIGN_IDENTITY` would shadow the gitignored `Config/*.local.xcconfig` override.
