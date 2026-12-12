# Browser-game `i18n.js` — verbatim source

Elaboration for the `Localization (i18n)` section of `.ai/stacks/browser-game.md`.
Copy this file's code block verbatim into the game repo as `i18n.js`; the overlay
carries the rules around it (loading order, framework-managed `#game-nav`, re-copy
when adding keyboard controls).

```javascript
(function () {
  "use strict";

  var SUPPORTED = ["en", "de"];
  var STORAGE_KEY = "gg-lang";

  function detect() {
    var stored = null;
    try { stored = localStorage.getItem(STORAGE_KEY); } catch (e) {}
    if (stored && SUPPORTED.indexOf(stored) !== -1) return stored;
    var nav = (navigator.language || "en").toLowerCase();
    return nav.indexOf("de") === 0 ? "de" : "en";
  }

  window.GG_LANG = detect();

  window.ggSetLang = function (lang) {
    if (SUPPORTED.indexOf(lang) === -1) return;
    window.GG_LANG = lang;
    try { localStorage.setItem(STORAGE_KEY, lang); } catch (e) {}
    window.dispatchEvent(new CustomEvent("gg-langchange", { detail: { lang: lang } }));
  };

  // Delegated on `document`, not on the button itself: some games' #game-nav
  // is managed by a UI framework (e.g. a dc-tool-bundled game whose runtime
  // mounts a React root over it) that periodically recreates its DOM
  // subtree from the framework's own tracked template — silently dropping
  // any listener attached directly to a child node (and stripping raw
  // `onclick="..."` attributes, since a framework like React expects a
  // function-valued prop, not a string). A listener on `document` is
  // outside that subtree, so it survives regardless of how often the
  // button node underneath it gets replaced; it just re-checks
  // `event.target` on every click. See the "Framework-managed #game-nav"
  // note below.
  document.addEventListener("click", function (e) {
    var btn = e.target.closest && e.target.closest("#gg-lang-toggle");
    if (!btn) return;
    window.ggSetLang(window.GG_LANG === "en" ? "de" : "en");
    // Games with keyboard-driven controls (e.g. Enter/Space to confirm) can
    // otherwise re-trigger this button via the browser's native
    // button-activation-on-keypress behavior if it retains focus after the
    // mouse click — confirmed with game-nibbles, where a post-toggle Enter
    // press (a real gameplay key) silently flipped the language back.
    if (typeof btn.blur === "function") btn.blur();
  });

  function injectToggle() {
    // A pre-existing button (e.g. static markup inside a framework-managed
    // #game-nav — see below) is left alone; the delegated listener above
    // already covers clicks on it.
    if (document.getElementById("gg-lang-toggle")) return;

    var nav = document.getElementById("game-nav");
    if (!nav) return;

    var sep = document.createElement("span");
    sep.setAttribute("aria-hidden", "true");
    sep.style.color = "#5a6072";
    sep.textContent = "·";

    var btn = document.createElement("button");
    btn.id = "gg-lang-toggle";
    btn.type = "button";
    btn.title = "Switch language";
    btn.style.cssText =
      "background:none;border:none;padding:0;margin:0;font:inherit;color:#8fd8e8;cursor:pointer";
    btn.textContent = window.GG_LANG.toUpperCase();

    window.addEventListener("gg-langchange", function (e) {
      var b = document.getElementById("gg-lang-toggle");
      if (b) b.textContent = e.detail.lang.toUpperCase();
    });

    nav.appendChild(sep);
    nav.appendChild(btn);
  }

  if (document.readyState === "loading") {
    document.addEventListener("DOMContentLoaded", injectToggle);
  } else {
    injectToggle();
  }
})();
```

## Framework-managed `#game-nav` — why the listener is delegated

Some bundled games (identified by a `data-dc-script` / `type="text/x-dc"`
marker) mount a full UI framework (React, via the dc-tool runtime) over the
**entire page**, `#game-nav` included, even when `#game-nav` itself is static,
hand-written markup rather than part of the game's own `class Component`
template. That framework periodically recreates `#game-nav`'s DOM subtree from
its own tracked copy — confirmed with Playwright against a real pilot
(`game-iron-valhalla`): a button injected by `injectToggle()` flickered in and
out during the first ~0.5s of settling re-renders, then vanished for good and
never came back. The same is true for a raw `onclick="..."` attribute added to
static markup by hand — React silently strips it (it expects a function-valued
`onClick` prop, not a string) rather than erroring loudly, so the failure mode
is "button visible, does nothing," not a crash. The overlay carries the rule
that follows from this: add the button as static markup with a static "EN/DE"
label and let the delegated listener above pick it up. `release-notes.js` relies
on the same pattern for the version badge.

## Re-copy the file when a game gains keyboard controls

Copies taken before the `btn.blur()` fix above leave the toggle focused after a
click, so a gameplay key that isn't `preventDefault()`'d — `Enter`, `Space` —
re-triggers it via the browser's native button-activation-on-keypress and
silently flips the language back. Harmless while a game is mouse-only, which is
why an older copy can sit unnoticed for months; it becomes a live bug the moment
keys are wired up. The symptom looks like a broken language toggle, not a
keyboard problem, and it took a Playwright session to pin down the first time
(`game-nibbles`).
