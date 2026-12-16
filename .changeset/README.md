# Changesets for Design Studio

Design Studio uses a lightweight Changesets workflow powered by `opraying/mbt-xtool/changeset` so app releases stay completely independent from `mbt-workspace` core module release trains.

## Adding a Changeset

When making a user-facing change, create a markdown file `.changeset/<short-slug>.md`:

```markdown
---
bump: minor
---

Short summary of what changed for users.
```

Valid bump levels: `patch`, `minor`, `major` (standard Changesets `"design-studio": minor` syntax is also supported).

## Release Flow

1. Merging PRs containing `.changeset/*.md` into `main` automatically opens or updates a `chore: release vX.Y.Z` PR that updates `mx.jsonc`, `moon.mod`, and `CHANGELOG.md` and consumes the pending changeset files.
2. Merging that Release PR into `main` builds the Web + macOS release artifacts via `mx pack`, deploys the live preview to GitHub Pages, and creates the GitHub Release `vX.Y.Z`.
