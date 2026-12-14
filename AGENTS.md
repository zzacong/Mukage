# AGENTS.md

Mukage is a small SwiftUI app. All code lives in the single `Mukage` target under `Mukage/`; there is no separate framework, package, or test target.

## Build

```
xcodebuild -scheme Mukage build
```

## Domain

Terms live in `GLOSSARY.md`. Use its vocabulary; don't invent synonyms.

## Conventions

- Conventional Commits: `<type>(<scope>): <imperative description>`.
- Build the simplest thing that works. No abstraction until the app actually needs it.
