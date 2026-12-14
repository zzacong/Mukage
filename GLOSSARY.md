# GLOSSARY.md

Mukage's domain vocabulary. Add a term here once it's settled, and use it consistently in code, issues and docs.

## Toggle

The only menubar status item (`chevron.left` when Collapsed, `chevron.right` when Expanded) that switches state on left-click and opens the app menu on right-click or Control-click. The Toggle is also the divider: icons to its left are hidden while Collapsed, icons to its right stay visible.

## Collapsed

The default state where every menubar icon to the left of the Toggle is hidden. Implemented with a macOS 27 visibility assertion that allows only the Toggle and the apps whose icons sit to its right.

## Expanded

The temporary state where every menubar icon is visible; automatically returns to Collapsed after 10 seconds (deferring while `⌘` is held and resetting on release).
