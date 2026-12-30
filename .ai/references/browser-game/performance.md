# Fast loading and rendering for graphics-heavy games

Referenced from `.ai/stacks/browser-game.md` → *Game Loop*.

Collected findings for 3D browser games (three.js, WebGL 2 / WebGPU). Every entry
says how sure it is:

- **[measured]** — we changed or switched something and compared numbers.
- **[seen]** — read in the shipped code of another fast three.js city game; its
  effect on *our* games is not measured.
- **[idea]** — plausible, not tried yet.

Add to it when you learn something: one entry, with number, date and repo.
Dead ends belong in here too. Details and raw data stay in the game's own repo.

---

## 1. Measure first: what is the brake?

| Test | Result | Then the brake is |
|---|---|---|
| Quarter the pixels (half width, half height) | fps rises clearly | GPU: pixels, shaders, post effects |
| Quarter the pixels | fps stays the same | CPU, or the GPU's geometry load |
| CPU profile (DevTools / CDP `Profiler`) | hardly any idle time | CPU: draw preparation, simulation, scripts |
| Hide everything (`visible = false`) | what is left is the fixed cost per frame | simulation, post effects, scene traversal |
| Hide one kind of object at a time | time saved is the **most** batching it can bring | — |

Do this **before** optimising: it takes minutes and shows the ceiling.

- Take the median of several rounds and alternate between the variants. The first
  reading after hiding something is often wrong (new pipelines are compiled), and
  a shared test machine swings by a factor of two. **[measured]** rhyflitzer
  Zürich PoC, 2026-12-30: the same scene read 76 to 149 ms in one session.
- **Wait until the world has finished loading.** **[measured]** Zürich PoC,
  2026-12-30: 45 s after start the page was still building tiles, about 19 of
  54 ms per frame. That hid the real costs and led to a wrong ceiling. Poll the
  loader's queue until it is empty; after that, readings repeated within 1–2 ms.
  Then measure loading and drawing separately.
- Mind the display's cap: 16.6 ms means "at most", not the true cost.
- Report milliseconds per frame, not only fps: milliseconds can be subtracted.
- Software rendering (SwiftShader) says nothing about fps. Draw calls, triangles,
  bytes and stage times are still valid there. See
  [`gpu-browser-tests.md`](https://github.com/freaxnx01/ai-instructions/blob/main/.ai/references/browser-game/gpu-browser-tests.md).

## 2. Drawing

**Draw calls are trips, triangles are the cargo.** Each call costs CPU time in
three.js, whatever it draws. Loaded or generated geometry makes no difference to
the frame rate.

- **Many small meshes brake the CPU.** **[measured]** Zürich PoC, 2026-12-30,
  1600×900, world loaded, about 2200 tile meshes: 37 ms per frame (27 fps), and
  16.6 ms or less (the display's cap) with all objects hidden. A quarter of the
  pixels changed nothing.
- **There may be no single culprit.** **[measured]** there, saved by hiding one
  kind: houses 6.5 ms, shadows 5, far city 4.6, lamps, signals and fountains 4,
  roads and rails 4, trees 3. Look for (tiles × materials): 24 tiles with up to
  19 wall materials each made about 450 wall meshes.
- **Ways to get fewer calls:**
  - `InstancedMesh` for one geometry in many places.
  - `BatchedMesh` for different geometries with one material. **[seen]** used for
    nearly everything: about 130 calls and 0.8 M triangles per frame in a whole
    city, about 42 fps on the test machine (ours: 27; different places, so only a
    rough comparison).
  - One material with an atlas or a kind number per vertex instead of many
    materials. **[seen]**
  - Not `BundleGroup`, see *Dead ends*.
- **Really merging pays.** **[measured]** Zürich PoC, 2026-12-30: one wall mesh
  per tile instead of up to 19 (what differed became a number per vertex), far
  tiles in blocks of 3 × 3, and one visibility test per tile instead of one per
  mesh: 21 to 38 % less time per frame, at three places in two series.
- **Mind the limit of 8 vertex buffers** in WebGPU: interleave attributes before
  merging, or the pipeline fails and the mesh is silently missing.
- **Don't batch across the whole world:** a batch that reaches behind the camera
  is drawn as a whole unless it culls its parts. **[idea]**
- **Simplify with distance.** **[seen]** Trees are meshes up to 70–190 m, then
  flat pictures rendered from those same meshes, so light and season still fit.
  Far houses are plain boxes that are switched off when the real house stands.
- **Shadows draw the scene a second time.** **[seen]** Two shadow maps on phones:
  one for what stands still, redrawn only when out of date, plus the moving things
  on a copy of it every frame.
- **Static objects need no matrix updates** (`matrixAutoUpdate = false`).
  **[measured]** Zürich PoC: 37.3 → 36.4 ms. Cheap, but no rescue.

## 3. Loading

- **Bake what never changes.** **[measured]** rhyflitzer, 2026-12-18: terrain
  patches computed in the build step instead of the browser: that stage 13.5 →
  3.3 s, the whole load 10 s shorter.
- **Pack numbers tightly.** **[measured]** rhyflitzer: a quantised terrain format
  cut the download from 4.0 to 1.3 MB.
- **Fix hot loops before adding workers.** **[measured]** rhyflitzer: a faster
  geometry lookup took the load from 58 to 44 s.
- **Keep the parse cost in mind:** a large JSON travels compressed but is parsed
  at full size. **[measured]** rhyflitzer: 9.4 MB of world JSON; its stage took
  0.4 s on a fast machine and 8.6 s at a quarter of the CPU speed on a slow line.
- **Watch the memory peak, not only the end value.** **[measured]** rhyflitzer:
  about 650 MB of JS heap right after the build, 216 MB later. The peak is what
  kills tablets.
- **Stream the world in tiles** and split building one into small steps
  (generators that yield after a few milliseconds). Both our PoC and the other
  game do. The far view comes from small overview files that are there first.
  **[seen]**
- **Building tiles on the main thread costs frame rate for as long as it runs.**
  **[measured]** Zürich PoC: about 19 ms per frame, for a minute after the start.
- **Find the hitches first, then think about a worker.** **[measured]** there: a
  CPU profile per long step showed needless work (every tile walked all 617,000
  points of the city; a ring was cut again for every cell). Sorting by place and
  finer steps cut the steps over 25 ms by 94 to 97 % and the build time by about
  40 %, with byte-identical geometry. A worker for one of about a dozen stages
  then gained only 11 % loading time: frames get shorter only once nearly all
  stages have moved.
- **Generate textures, sounds and simple models in the browser** to save download.
  **[seen]** A whole city started with about 30 MB, of which 19 MB map data. It
  saves bytes, **not** frame time.
- **Show something early.** **[measured]** rhyflitzer, 2026-12-11: the start
  screen waited for the whole world, 145 s on a simulated weak laptop.
- **Tell the player when WebGL or WebGPU is missing**, instead of a frozen
  loading bar.

## 4. Adapting to the device

- **Three levels in one table** (low, medium, high): shadow map size, view
  distances, share of grass, number of cars and people, post effects, pixel ratio.
  **[seen]** The same scene ran at 55, 42 and 30 fps. Touch devices start on low.
- **Regulate while playing.** **[seen]** A ladder of small steps: resolution
  first, then props and trees, then people and traffic, shadows last. A short
  trial with far fewer pixels shows whether pixels are the problem at all. The
  result is stored for the next start.
- **A steady 30 fps beats an uneven 38.** **[seen]**
- **Guard against crash loops:** remember a load that never finished and start the
  light profile next time. Built in rhyflitzer after school tablets hung in a
  reload loop.

## 5. Looks that cost little

- **Paint surfaces in the shader:** grain, setts, cracks, repair patches from
  world coordinates and noise. Sharp at any distance, no large textures. **[seen]**
- **Birds and people** from one shared batch, only near the player. **[seen]**
- **Glass** as its own transparent mesh without depth write, so the inside shows;
  one such mesh per vehicle type, shared by all. **[seen]**

## 6. Dead ends

- **Switching from WebGPU to WebGL 2 for speed.** **[measured]** Zürich PoC,
  2026-12-30: 12–13 fps and 11–12 fps on the same spot (while loading). The API was not the brake,
  the number of objects was.
- **`BundleGroup` (WebGPU render bundles) around whole tiles**, three.js r187.
  **[measured]** Zürich PoC, 2026-12-30: 37 → 55 ms, although the draw calls it
  counts fell from over 700 to 174. three.js still checks every object in a bundle
  each frame, and a bundle can't cull its parts. Merge geometry instead.
- **Lowering the resolution when the CPU is the brake.** **[measured]** no gain,
  see section 2.
- **Replacing model files with generated geometry for frame rate.** It saves
  download only.
