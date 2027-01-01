[//]: # (Stack overlay — loaded together with .ai/base-instructions.md for browser-game projects that are built with Vite)

# Browser Game Stack Overlay (TypeScript + Vite)

Applies on top of `.ai/base-instructions.md` for **large** `game-*` repos: TypeScript, bundled by
Vite, shipped as a static site on GitHub Pages.

Use this stack when a game has outgrown a handful of hand-served files: hundreds of modules, npm
libraries such as Three.js, a real test suite. First user: `game-halberdia`. Everything smaller uses
`browser-game`, which ships without a build step. **Use one of the two, never both.**

---

## Tech Stack

| Layer | Technology |
|---|---|
| Language | TypeScript, `strict`, `noUncheckedIndexedAccess`, `noUnusedLocals`, `noUnusedParameters` |
| Build | Vite, `base: './'`, output in `dist/` (never committed) |
| Tests | Vitest for logic, a real GPU browser for what is seen |
| Rendering | `<canvas>` (2D, WebGL, Three.js) + `requestAnimationFrame`; plain DOM for menus, no UI framework |
| Libraries | npm, pinned by `package-lock.json`; few, and each with a reason |
| Hosting | GitHub Pages, source **"GitHub Actions"**: the deploy workflow builds and uploads `dist/` |
| Node | the version in the workflows; `npm ci`, never `npm install`, in CI |

---

## Project Structure

```text
index.html              ← entry for Vite
src/                    ← all code; *.test.ts beside what it tests
src/sim/                ← game rules only: no DOM, no graphics, no clock (if the game has a simulation)
public/                 ← copied as it is: models, textures, CNAME, .nojekyll
vite.config.ts  tsconfig.json  package.json  package-lock.json
.github/workflows/      ← tests.yml (every PR), deploy.yml (push to main)
```

`dist/` and `node_modules` are ignored. Never commit built files, and never edit them by hand.

---

## Conventions

- No `any`, no `@ts-ignore`. `@ts-expect-error` only with a reason beside it.
- Separate **state**, **render** and **input**: render reads state and never changes it.
- Simulation in fixed steps, rendering at whatever rate the screen has. Pause in a hidden tab.
- **Lockstep or replays need determinism:** in the simulation no `Math.random`, no `Date`, no
  dependence on the frame rate or on the order of object keys. New state belongs in the checksum
  and in saved games.
- Old saved games must still load, or be refused with a clear message.
- A new dependency needs a reason in the PR: what it does, its size in the bundle, its licence.

---

## Testing

Base's TDD rule applies in full, unlike in the buildless stack: there is a test runner.

- `npm run check` (types) and `npm test` must be green before a PR is opened.
- A slow suite is split with `vitest --shard`, not trimmed.
- What is seen is checked in a browser as well: page loads without console errors, the changed thing
  is visible and works. Take a screenshot for the PR.
- Run browser checks on the **GPU browser** (`PW_CDP_ENDPOINT`), never silently on SwiftShader:
  [`gpu-browser-tests.md`](https://github.com/freaxnx01/ai-instructions/blob/main/.ai/references/browser-game/gpu-browser-tests.md)
- Run checks in the foreground, and push the branch **before** a long check.
- Sound and feel cannot be tested by an agent: say so in the PR and name what a person should try.

---

## Versioning, Changelog, Languages

The **repo's own `CLAUDE.md` says where the version lives**, and it lives in exactly one place. A game
with in-game news keeps it as the top entry of that list. Do not add `version.js`, `i18n.js` or
`release-notes.js` from the buildless stack beside an existing mechanism.

Every text a player sees exists in German and English, in the same PR. News are written for players:
what changed in the game, not in the code.

---

## Multiplayer and Security

- WebRTC data channel between players. A small relay for exchanging room codes is fine; game state
  never goes through a server.
- Check everything that comes from a peer, a link, a file or a saved game before using it.
- Player scripts run in a sandbox with limits on time and memory, never in `eval` or `new Function`.
- Client code is public: no keys, tokens or secrets, also not in the build variables.
- Workflows pin actions to a commit SHA and ask for the smallest permissions.

---

## Agent Guardrails (stack-specific)

- Do not replace Vite, add a UI framework or convert files to JavaScript.
- Do not commit `dist/`, `node_modules` or secrets.
- Do not weaken, skip or delete a test to get a green run.
- Assets need a licence that allows publishing; record the source in the credits file.
- Do not change the look of things the issue does not mention.

---

## Essential Commands

```bash
npm ci            # exactly what the lock file says
npm run dev       # local server
npm run check     # types
npm test          # all tests; npx vitest run src/foo.test.ts for one file
npm run build     # into dist/
```

---

## Project Scaffold Checklist (browser-game-vite)

- [ ] `tests.yml` on every PR, `deploy.yml` on push to `main`, Pages source "GitHub Actions"
- [ ] `public/CNAME` if the game has its own address
- [ ] `.gitignore` with `node_modules`, `dist/`, `.worktrees/`
- [ ] `README.md` with origin and licences of assets
- [ ] `CLAUDE.md` with the repo's own rules: version, texts, what must stay deterministic
- [ ] Hub card in `freaxnx01.github.io/games/index.html`
- [ ] Branch protection on `main`
