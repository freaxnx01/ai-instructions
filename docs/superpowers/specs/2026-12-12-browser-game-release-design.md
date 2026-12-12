# Browser-game releases on every live push, with in-game release notes (DE/EN)

Issue: freaxnx01/ai-instructions#69 (rule, entry format, `release-notes.js`).
Siblings: freaxnx01/agent-workflow#813 (reusable workflow),
freaxnx01/game-rhyflitzer#1918 (pilot, two games in one repo).

This spec is the **shared contract** for all three issues. The workflow and the
pilot implement against the interfaces defined here.

## Maintainer decisions (2026-12-12, not reopened)

- Channel switch per game: `beta` keeps major `0` (feat or breaking -> minor,
  fix/perf -> patch); `stable` is plain SemVer. Flipping to `stable` makes the
  next release `1.0.0`.
- Every push to `main` (= live) is a release when it carries a `feat`, `fix`,
  `perf` or breaking commit for that game; `chore`/`docs`/`test`/`ci`/`refactor`
  only -> no release.
- Several games in one repo: one `CHANGELOG.md`, `version.js`, `release.json`
  per game folder; commits are attributed per game by path; tags carry a
  per-game prefix.
- Each changelog entry is written in DE and EN when it is written.
- Clicking the in-game version badge opens the recent release notes in
  `window.GG_LANG`, with what is new since the last visit highlighted.

## Protected `main`: version comes from the tag at deploy time

Evidence (2026-12-12, `gh api .../branches/main/protection`):
game-rhyflitzer `main` requires a PR with 1 approving review and the `tests`
check; no repo has rulesets. Classic protection has no bypass for the Actions
bot, and agent-workflow states the pipeline App "must not be a bypass actor on
the consumer's main" (`agent-implement.yml`, merge-gate token comment).

Decision: **the release workflow never commits to `main`.** It pushes only a
tag (tags are unprotected) and a GitHub Release, and it **deploys Pages itself**:
it writes `version.js` and `release-notes.json` into the Pages artifact, not
into the repo. Consequence: a game repo switches Pages from "deploy from branch"
to "GitHub Actions" once, as a maintainer step.

## Interfaces

### `release.json` (committed, one per game folder)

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

### Changelog entry (bilingual)

```markdown
- `2026-12-12 12:30` Die **Niederdorfstrasse** ist im Schatten nicht mehr blau.
  - en: The **Niederdorfstrasse** no longer turns blue in the shade.
```

- Main line: timestamp (Europe/Zurich) + German text. Indented sub-bullet `- en:`:
  English text. Same bold keywords and `<kbd>` keys in both.
- An entry's **identity** is its main line. Rewording it after a release makes
  it count as new in the next release.
- Entries without an `- en:` line (everything written before this rule) are
  shown unchanged in both languages.
- The file stays hand-written and is never regenerated; nobody cuts it on
  release any more. PRs keep adding under `## [Unreleased]`; old hand-cut
  sections stay as they are.

### Release membership

Entries of release `N` = entries under `[Unreleased]` at the tagged commit whose
identity does not occur anywhere in the game's `CHANGELOG.md` at the previous
tag. No previous tag -> every `[Unreleased]` entry. `### Added/Changed/Fixed`
grouping is kept. The GitHub Release body is exactly these entries.

### Version bump

Commits `git log <prevTag>..HEAD -- <paths>`; type from the Conventional Commit
subject (`!` or a `BREAKING CHANGE:` footer = breaking).

| channel | breaking | feat | fix/perf | other only |
|---|---|---|---|---|
| beta | minor | minor | patch | no release |
| stable | major | minor | patch | no release |

No previous tag: `beta` -> `0.1.0`, `stable` -> `1.0.0`. `stable` with a
previous `0.x` tag -> `1.0.0`.

### `release-notes.json` (generated into the Pages artifact, never committed)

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
Releases. Text keeps the changelog markdown (bold, code, `<kbd>`).

### `version.js`

The committed file keeps its form (`window.GAME_VERSION = "..."` or
`export const VERSION = "..."`); its committed value is only what local dev
shows. Deploy replaces the first string literal with the game's latest tag
version. Never bump it by hand.

### `release-notes.js` (verbatim snippet, classic script like `i18n.js`)

- Loads after `i18n.js`. Delegated `document` click listener on
  `[data-gg-release-notes]` (works under framework-managed DOM like
  `#gg-lang-toggle`); `preventDefault()`, so the badge may keep a CHANGELOG
  `href` as no-JS fallback. Attribute value = URL of the JSON, empty ->
  `release-notes.json` relative to the page.
- Opens one modal panel (`#gg-release-notes`): title "Neuigkeiten"/"What's new",
  per release `vX.Y.Z - date`, entries in `GG_LANG`, falling back to `en`, then
  `de`. Close button, <kbd>Esc</kbd>, backdrop click. Re-renders on
  `gg-langchange`. Keydown while open does not reach the game.
- Text is HTML-escaped first; then only `**b**`, `` `code` `` and `<kbd>`
  are turned back into markup. No `innerHTML` of raw text.
- Highlight: `localStorage["gg-notes-seen:" + <resolved JSON URL>]` holds the
  last version seen. Releases newer than it get a "NEU"/"NEW" marker. Nothing
  stored -> only the latest release is marked. Opening the panel stores
  `current`. Storage errors are ignored.
- Fetch failure -> a one-line "Keine Release-Notes verfügbar." /
  "No release notes available." in the panel.
- Exposes `window.ggOpenReleaseNotes(url?)`; nothing else on `window`.

## Rule placement (ai-instructions)

The overlay has ~600 bytes of CLAUDE.md budget left
(`scripts/check-claude-md-size.sh`: browser-game 38889 of 39500). So the overlay
only states the operative rules in place of the current manual release flow and
links two new references:

- `.ai/references/browser-game/release.md` — channel, bump table, membership,
  schemas, multi-game repo, Pages-from-Actions setup.
- `.ai/references/browser-game/release-notes-js.md` — the verbatim snippet.
- `.ai/references/browser-game/changelog.md` — bilingual entry format; "never
  cut by hand" replaces the cutting instructions.

## Out of scope

The workflow (agent-workflow#813), the pilot (game-rhyflitzer#1918), rolling
it out to other game repos, the games hub.
