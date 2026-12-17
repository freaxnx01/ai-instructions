# Browser tests on a real GPU — no silent software fallback

Referenced from `.ai/stacks/browser-game.md` → *Tooling & Testing*.

## Why

A headless Chromium without a GPU renders WebGL through **SwiftShader** (or
Mesa **llvmpipe**): correct pixels, but around **1 frame a second** for a 3D
scene. Tests then crawl, time out, and get "fixed" with ever longer waits —
which hides frame-rate-dependent bugs instead of finding them.

Measured in `game-rhyflitzer` (2026-10/12):

- One test file: **88 s** on the GPU browser vs **949 s** under SwiftShader (10.8×).
- A tiled 3D city page: ~1 fps under SwiftShader, so one page test took 1–4
  minutes, and a whole feature's page tests were run for hours on a software
  renderer before anyone noticed the file launched its own SwiftShader Chromium.

## The rule

1. **Connect to the GPU browser** when it is configured (e.g. `PW_CDP_ENDPOINT`,
   `chromium.connect_over_cdp(...)`). Never `chromium.launch()` a local browser
   with `--use-angle=swiftshader` as the default path.
2. **Check the renderer right after the page is ready** and fail fast:

   ```python
   RENDERER = """() => {
     const gl = document.createElement('canvas').getContext('webgl2');
     const d = gl && gl.getExtension('WEBGL_debug_renderer_info');
     return d ? gl.getParameter(d.UNMASKED_RENDERER_WEBGL) : '';
   }"""
   name = page.evaluate(RENDERER)
   if re.search(r"swiftshader|llvmpipe", name, re.I) and os.environ.get("PW_ALLOW_SOFTWARE_GL") != "1":
       pytest.fail(f"software renderer ({name}); use the GPU browser or set PW_ALLOW_SOFTWARE_GL=1")
   ```

   For WebGPU pages also check the adapter: `adapter.isFallbackAdapter` must be
   false and `adapter.info` must not name a CPU/software device.
3. **Software rendering is opt-in only** (`PW_ALLOW_SOFTWARE_GL=1`), for a
   machine that has no GPU browser at all. No GPU browser and no opt-in → the
   test fails with that message; it never falls back silently.
4. **GPU browser down** (`socket hang up`, `Target closed`, connect timeout):
   retry once, then report the outage. Do not switch to SwiftShader to get a
   green run.
5. **Real frame rates expose real bugs.** A test that passes only at 1 fps
   (or only with a long wait) is a finding about the page or the test — fix it,
   don't pad the timeout.

## WebGPU needs a secure context

`navigator.gpu` exists only on **https** or **localhost**. A test server on a
LAN IP over plain http (`http://192.168.x.y:port`) has no WebGPU at all, so the
page silently takes its WebGL2 fallback and the **WebGPU path goes untested**.
If the game's main renderer is WebGPU, serve the test page to the GPU browser
as `localhost` (port relay or tunnel into the browser host) or over https, and
assert `navigator.gpu` plus a non-fallback adapter before trusting the run.
