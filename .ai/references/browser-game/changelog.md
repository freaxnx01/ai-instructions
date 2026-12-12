# Browser-game changelog — full rules

Elaboration for the `Changelog` section of `.ai/stacks/browser-game.md`. The
overlay carries the operative rules; this file carries the reasons and the
detail.

## Who reads it

A game's `CHANGELOG.md` is read by the person playing it — clicking the version
badge in the game opens the recent entries in a panel
([`release-notes-js.md`](https://github.com/freaxnx01/ai-instructions/blob/main/.ai/references/browser-game/release-notes-js.md)),
and the badge keeps a link to this file as its no-JS fallback. So the entries are
written by hand, and they are the deliverable: an entry says what changed *in the
game* („Die Turmhöhe ist jetzt wählbar…"), not what changed in the repo. Each PR
appends its entry under `[Unreleased]` in that voice. This file stays the source
— `release-notes.json` is generated from it by way of the GitHub Releases.

## Entry format

Each entry is **bilingual**: the main line is German, with the English text as
an indented `- en:` sub-bullet. Both are written in the same PR, by whoever
writes the entry — never left for later.

```markdown
- `2026-12-12 12:30` Die **Niederdorfstrasse** ist im Schatten nicht mehr blau.
  - en: The **Niederdorfstrasse** no longer turns blue in the shade.
- `2026-10-10 22:32` Mit <kbd>U</kbd> legen die Pontoniere eine **Pontonbrücke** über den Rhein.
  - en: Press <kbd>U</kbd> and the pontoniers lay a **floating bridge** across the Rhine.
```

Both lines carry the **same bold keywords and the same `<kbd>` keys** — the panel
shows one or the other depending on `window.GG_LANG`, so a keyword bolded only in
the German line is invisible to half the players. Entries written before this rule
have no `- en:` line; they stay as they are and are shown unchanged in both
languages.

### Timestamp

Every entry leads with the date and time the change was made, as a code span:
`YYYY-MM-DD HH:MM`. A player coming back after two days can then see what is new
since their last visit without reading every line — a release date alone cannot
do that while weeks of changes pile up under `[Unreleased]`.

- **Local time, not UTC.** The reader is a player in Switzerland, not a server.
  Take it from `TZ=Europe/Zurich date '+%F %H:%M'` — never from a bare `date`:
  a CI runner's clock is UTC and would stamp every entry one or two hours early.
- **No second UTC time and no offset.** It doubles the noise on every line for a
  reader who does not need it. The file states the zone once, in its intro:
  *"Every entry carries the date and time it went live, in Swiss local time
  (Europe/Zurich)."*
- **Rewording an entry keeps its timestamp.** The time says when the change
  arrived, not when the sentence was last polished.
- **Backfilling a changelog that has none:** take each entry's time from the
  commit that first introduced the line (`git log --reverse --format=%cI -S'<a
  distinctive phrase>' -- CHANGELOG.md | head -1`), converted to local time.

### Order

Newest first within each section (`Added`, `Changed`, `Fixed`, …), so a new
entry goes at the top of its section.

### Bold keywords

Bold **one to three keywords** per entry — the thing the entry is about, so the
changelog can be skimmed by its bold words alone: **pontoon bridge**,
**rear-view mirror**, **Bahnhof Sisseln**. A keyword is a noun phrase of a few
words, never a whole sentence, and never more than three per entry — bolding
everything bolds nothing.

### Keys and buttons

Keys the player presses go in `<kbd>` — `<kbd>J</kbd>`, `<kbd>F3</kbd>`,
`<kbd>Tab</kbd>` — which GitHub renders as key caps. Do **not** bold them:
a controls-heavy entry easily names five keys, and five bold keys drown the
keywords. On-screen labels that are not the subject of the entry go in plain
quotes.

## Nobody cuts the file

`[Unreleased]` is the only section a PR ever touches, and it keeps growing. The
release workflow derives each release from the entries that are new since the
previous tag (an entry's identity is its main line) and puts that per-version
split into the GitHub Release and `release-notes.json` — see
[`release.md`](https://github.com/freaxnx01/ai-instructions/blob/main/.ai/references/browser-game/release.md).

So: **do not rename `[Unreleased]` to a version heading, and do not bump
`version.js`.** Sections that were cut by hand before this rule stay where they
are; they sit below `[Unreleased]` and are never reconsidered. Rewording an
entry's main line after it shipped changes its identity and makes it appear once
more in the next release — a reason to get the sentence right in the PR that
adds it.

## Never regenerate the file

**Never run `git cliff -o CHANGELOG.md`.** It rewrites the whole file from
commit subjects and deletes the player-facing prose of every earlier release —
confirmed the hard way while cutting `game-wipfelkratzer` v0.6.0 (2026-09-17).

`cliff.toml` stays in the repo and `git-cliff` stays useful for *reading* the
Conventional Commits since the last tag (`git cliff --unreleased` to stdout) —
as a source to write from, never as a generator that overwrites the file.
GitHub **Release notes** are separate from `CHANGELOG.md`, and for this stack
they are not generated from commits either: the release body is exactly the
hand-written entries that are new since the previous tag.
