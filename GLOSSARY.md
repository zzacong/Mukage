# GLOSSARY.md

Mukage's domain vocabulary. Add a term here once it's settled, and use it consistently in code, issues and docs.

## Toggle

The always-visible menubar status item (`chevron.left` when Collapsed, `chevron.right` when Expanded) that switches state on left-click and opens the app menu on right-click or Control-click.

## Separator

The menubar status item positioned to the left of the Toggle. Renders as a subtle vertical line when Expanded, and expands to a large width when Collapsed to push all icons to its left off-screen.

## Collapsed

The default state where the Separator hides all menubar icons positioned to its left.

## Expanded

The temporary state where icons to the left of the Separator are visible; automatically returns to Collapsed after 10 seconds (deferring while `⌘` is held and resetting on release).
