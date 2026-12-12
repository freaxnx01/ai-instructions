# Browser-game releases — full rules

Elaboration for the `Versioning (stack binding)` section of
`.ai/stacks/browser-game.md`. The overlay carries the operative rules; this file
carries the reasons, the schemas and the one-time setup per repo.

## Why every live push is a release

A `game-*` repo has no staging environment: a push to `main` *is* the live site
on GitHub Pages. So the moment a change lands, players have it — and a release
that is cut by hand weeks later describes a version nobody ever played. The
release is therefore cut by the workflow, on the same push that deploys, and the
player can read what changed by clicking the version badge in the game.

Consequences worth knowing before adopting this:

- Nobody bumps `version.js` by hand and nobody cuts `CHANGELOG.md` by hand.
  Both are done at deploy time (see below).
- Locally served, a game shows the committed `version.js` value, which is no
  longer kept in sync with the tag. That is expected; the deployed site is
  right.

## Channel switch and bump table

Each game carries a `release.json` with a channel. In `beta` the major stays
`0` — a game in its beta phase gets minor and patch bumps only, so the number
does not claim stability it does not have. Flipping the switch to `stable` makes
the next release `1.0.0`.

The commits that count are `git log <prevTag>..HEAD -- <paths>`; the type comes
from the Conventional Commit subject, and a `!` or a `BREAKING CHANGE:` footer
means breaking.

| channel | breaking | feat | fix/perf | other only |
|---|---|---|---|---|
| beta | minor | minor | patch | no release |
| stable | major | minor | patch | no release |

- "Other only" = the push carries nothing but `chore`/`docs`/`test`/`ci`/`refactor`
  for this game → no tag, no release, no new version badge.
- No previous tag: `beta` → `0.1.0`, `stable` → `1.0.0`. `stable` with a previous
  `0.x` tag → `1.0.0`.

## Release membership — which entries end up in a release

The entries of release *N* are the entries under `## [Unreleased]` at the tagged
commit **whose identity does not occur anywhere in that game's `CHANGELOG.md` at
the previous tag**. An entry's identity is its main line (timestamp + German
text). With no previous tag, every `[Unreleased]` entry belongs to the release.
The `### Added` / `### Changed` / `### Fixed` grouping is kept, and the GitHub
Release body is exactly these entries.

This is what lets the file stay uncut: `[Unreleased]` keeps growing, and the
per-version split lives in the GitHub Releases instead. Two things follow:

- **Rewording an entry's main line after it shipped makes it appear again** in
  the next release, because its identity changed. Fix a typo in an entry and
  expect to see that line in the next release notes.
- Sections that were already cut by hand in the past stay as they are; they are
  below `[Unreleased]` and are never reconsidered.

## `release.json` (committed, one per game folder)

```json
{ "channel": "beta", "tagPrefix": "v", "paths": ["."], "notes": 10 }
```

| Key | Required | Meaning |
|---|---|---|
| `channel` | yes | `"beta"` or `"stable"` |
| `tagPrefix` | no, `"v"` | Tag is `<tagPrefix>X.Y.Z`. A second game in a repo uses its own, e.g. `"zuerich-v"` |
| `paths` | no, `[<game folder>]` | git pathspecs, relative to the **repo root**, whose commits count for this game (`":(exclude)poc"` allowed) |
| `notes` | no, `10` | Releases kept in `release-notes.json` |

`version.js`, `CHANGELOG.md` and the generated `release-notes.json` live next to
`release.json`.

## `release-notes.json` (generated into the Pages artifact, never committed)

```json
{
  "current": "0.3.0",
  "releases": [
    { "version": "0.3.0", "date": "2026-12-12",
      "entries": [ { "time": "2026-12-12 12:30",
                     "de": "Die **Niederdorfstrasse** ...",
                     "en": "The **Niederdorfstrasse** ..." } ] }
  ]
}
```

Newest release first, at most `notes` releases, built from the game's GitHub
Releases. The text keeps the changelog's markdown (bold, code spans, `<kbd>`) —
`release-notes.js` escapes it and renders those three back. Add
`release-notes.json` to `.gitignore`: it is a build output of the deploy job, and
a committed copy would go stale and win over the generated one locally.

## Several games in one repo

One `CHANGELOG.md`, `version.js`, `release.json` and badge **per game folder**;
commits are attributed per game by `paths`, and each game has its own tag prefix
so the two version histories never collide (`v0.4.0` and `zuerich-v0.2.0`).

A change in shared code is entered in a game's changelog **only where a player
of that game notices it** — a shared-renderer fix that only shows up in one of
the two games is one entry, in that game's file, not two.

## Protected `main`: the version comes from the tag at deploy time

A game repo's `main` requires a PR with an approving review and a passing
`tests` check. Classic branch protection has no bypass list for the Actions bot,
and the agent pipeline App must deliberately *not* be a bypass actor on a
consumer's `main` — so the release workflow **never commits to `main`**.

Instead it:

1. computes the next version from `release.json` + the commits since the
   previous tag,
2. pushes only the tag `<tagPrefix>X.Y.Z` (tags are not protected) and creates
   the GitHub Release whose body is that release's changelog entries,
3. writes `version.js` (replacing the first string literal with the new version)
   and `release-notes.json` **into the Pages artifact**, not into the repo,
4. deploys that artifact to Pages itself.

### One-time setup per game repo

- Switch Pages from "deploy from a branch" to **GitHub Actions** — otherwise the
  branch deploy keeps serving the repo as-is and the artifact is ignored:

  ```bash
  gh api -X PUT repos/<owner>/<repo>/pages -f build_type=workflow
  # or: Settings → Pages → Source → "GitHub Actions"
  ```

- Add the caller workflow for the reusable
  [`game-release.yml`](https://github.com/freaxnx01/agent-workflow/blob/main/.github/workflows/game-release.yml)
  from `freaxnx01/agent-workflow`, listing the game folders in its `games`
  input (one entry for a single-game repo, one per game folder otherwise).

Until a repo does both, nothing changes for it: no tags are cut and the existing
branch deploy keeps working.

## The badge that opens the notes

The existing version badge becomes the entry point:

```html
<a href="./CHANGELOG.md" data-gg-release-notes="./release-notes.json" id="game-version">v0.3.0</a>
```

- `data-gg-release-notes` is picked up by a delegated `document` listener, so it
  survives a framework-managed `#game-nav`. An empty value means
  `release-notes.json` relative to the page.
- Keep the `href` to `CHANGELOG.md`: `release-notes.js` calls
  `preventDefault()`, so the link is only followed when the script did not load.
- Load the script after `i18n.js`:

  ```html
  <script src="./version.js"></script>
  <script src="./i18n.js"></script>
  <script src="./release-notes.js"></script>
  ```

Source: [`release-notes-js.md`](https://github.com/freaxnx01/ai-instructions/blob/main/.ai/references/browser-game/release-notes-js.md)
— copy its code block verbatim, like `i18n.js`.
