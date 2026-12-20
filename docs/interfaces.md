# Mimic Interfaces

This document defines the architectural boundaries for `@dashkite/mimic`, a collection of `@dashkite/katana` stack combinators for headless browser automation and testing powered by Puppeteer.
For complete combinator descriptions and pipeline usage patterns, read [Reference](reference.md) and the package [README](../README.md).

## Public Interface

The public interface exposes the `Mimic` combinator namespace as the default export of `@dashkite/mimic` (`src/index.coffee`).
Callers at this boundary are untrusted.
Public combinators and their underlying `@dashkite/generic` dispatchers MUST validate preconditions—including active Puppeteer `Browser`, `BrowserContext`, `Page`, `ElementHandle`, and `JSHandle` stack targets as well as required scalar and option parameters—and fail fast by throwing descriptive `Error` instances on contract violations.

- **Lifecycle and Context Management (`Mimic.*`)**:
  - [`browser`](reference.md#browser) and [`browser.with`](reference.md#browserwith): Launches a headless Puppeteer `Browser` instance (with default or caller-supplied launch `options`) as the initial `[ browser ]` Katana stack.
  - [`context`](reference.md#context): Pushes an isolated `BrowserContext` created from the active `Browser` onto the stack.
  - [`page`](reference.md#page): Pushes a new Puppeteer `Page` created from the active context or browser onto the stack.
  - [`close`](reference.md#close): Closes the closable target (`Page`, `BrowserContext`, or `Browser`) at the top of the stack while leaving the stack intact via `K.peek`.
- **Page Configuration and Network Interception (`Mimic.*`)**:
  - [`agent`](reference.md#agent): Configures the client agent header string on the active `Page` (accepting raw strings or `agent/*` shorthand keys from `src/agents.yaml`).
  - [`console`](reference.md#console) and [`error`](reference.md#error): Attaches event listeners for browser `console` and uncaught `pageerror` events on the active `Page`.
  - [`mock`](reference.md#mock): Enables request interception on the active `Page`, routing requests matching a `RegExp` `pattern` to `handler` and continuing non-matching requests automatically.
- **Device, Viewport, and Media Emulation (`Mimic.*`)**:
  - [`viewport`](reference.md#viewport): Applies viewport dimensions and pixel-ratio settings (or `view/*` preset shorthands) to the active `Page`.
  - [`emulate`](reference.md#emulate): Applies composite device profiles (such as `iphone/15`, `pixel/8`, `ipad`, `mac/webkit`, or custom `{ viewport, ... }` descriptors) to the active `Page`.
  - [`media`](reference.md#media): Emulates CSS media types (such as `"print"`) and optional media feature preferences on the active `Page`.
- **Clock, Storage, Dialogs, and Cookies (`Mimic.*`)**:
  - [`clock.tick`](reference.md#clocktick): Advances the browser's Chrome DevTools Protocol virtual time budget by a specified duration in milliseconds.
  - [`storage.clear`](reference.md#storageclear): Clears both `localStorage` and `sessionStorage` on the active `Page`.
  - [`dialog.accept`](reference.md#dialogaccept) and [`dialog.dismiss`](reference.md#dialogdismiss): Registers listeners on the active `Page` to accept or dismiss native browser dialogs automatically.
  - [`cookies.get`](reference.md#cookiesget) and [`cookies.set`](reference.md#cookiesset): Pushes cookies read from—or writes cookie arrays onto—the active `Page` or `BrowserContext`.
- **Navigation and Synchronization (`Mimic.*`)**:
  - [`goto`](reference.md#goto), [`reload`](reference.md#reload), [`back`](reference.md#back), and [`forward`](reference.md#forward): Navigates page history and URLs (defaulting `waitUntil` to `"networkidle2"`).
  - [`wait`](reference.md#wait), [`sleep`](reference.md#sleep), [`waitFor`](reference.md#waitfor), and `waitForShadow`: Synchronizes execution across network-idle states, fixed delays in milliseconds, CSS selectors or in-page predicate functions, and custom element `shadowRoot` attachment.
- **DOM Selection, Traversal, and Evaluation (`Mimic.*`)**:
  - [`select`](reference.md#select) and [`shadow`](reference.md#shadow): Queries CSS selectors across a `Page`, `ElementHandle`, `JSHandle` (`ShadowRoot`), or array of handles, and traverses into attached `shadowRoot` handles.
  - [`attribute`](reference.md#attribute) and [`evaluate`](reference.md#evaluate): Extracts attribute values from `ElementHandle` targets or evaluates functions inside the browser context against the active `Page` or handle target.
- **DOM Interaction (`Mimic.*`)**:
  - [`type`](reference.md#type), [`click`](reference.md#click), [`blur`](reference.md#blur), [`upload`](reference.md#upload), [`drag`](reference.md#drag), [`drop`](reference.md#drop), [`scroll`](reference.md#scroll), `hover`, `focus`, `clear`, `press`, and `submit`: Executes pointer, keyboard, file-upload, scrolling, focus, input-clearing, and form-submission actions against the active `ElementHandle` (or `Page` for `scroll` and `press`).
- **Inspection, Diagnostics, and Terminal Reporting (`Mimic.*`)**:
  - [`visible`](reference.md#visible), [`accessibility`](reference.md#accessibility), [`content`](reference.md#content), and [`text`](reference.md#text): Filters visible element handles and pushes accessibility snapshots, full page HTML markup, or element `textContent` arrays onto the stack.
  - [`screenshot.image`](reference.md#screenshotimage) and [`screenshot.pdf`](reference.md#screenshotpdf): Captures PNG/JPEG screenshots (from a `Page` or `ElementHandle`) and PDF documents (from a `Page`).
  - [`screencast.start`](reference.md#screencaststart), [`screencast.stop`](reference.md#screencaststop), and [`screencast.record`](reference.md#screencastrecord): Records headless browser screencasts (`webm`, `mp4`, or `gif`) on the active `Page` via Puppeteer `ScreenRecorder` and `ffmpeg`.
  - [`report.console`](reference.md#reportconsole) and [`report.error`](reference.md#reporterror): Formats browser console messages (including `%c` CSS color directives) and page errors for color-coded terminal output.

## Internal Interfaces

Internal interfaces separate the Katana stack-combinator facade in `src/index.coffee` from the compiled preset catalog (`src/agents.yaml`) and the low-level Puppeteer execution layer (`src/metal/`).
Callers across internal subsystem boundaries are trusted.
Internal helpers share domain predicates and MUST NOT layer redundant defensive checks on top of the `@dashkite/generic` dispatch contracts defined in `src/metal/`.

- **Emulation Preset Catalog (`src/agents.yaml`)**:
  - Default YAML data export imported as `Agents` by `src/index.coffee`, defining shorthand keys for client agent strings (`agent/*`), viewport presets (`view/*`), and composite device descriptors (`mac/webkit`, `mac/chrome`, `iphone/15`, `pixel/8`, `ipad`, `ipad/pro`, `android/tablet`).
- **Puppeteer Handle Predicates (`src/metal/predicates.coffee`)**:
  - `isPage`: Predicate checking Puppeteer `Page` instances via `@dashkite/joy/type` `isKind`.
  - `isTarget`: Composite predicate matching either Puppeteer `Page` or `JSHandle` instances for polymorphic synchronization and query operations.
- **Metal Puppeteer Execution Layer (`src/metal/index.coffee`, `src/metal/*.coffee`)**:
  - Barrel module re-exporting `isPage` and `isTarget` alongside the underlying `@dashkite/generic` Puppeteer operations consumed by `src/index.coffee`: `accessibility`, `agent`, `attribute`, `back`, `blur`, `browser` (with `browser.with`), `clear`, `click`, `clock` (`clock.tick`), `close`, `content`, `cookies` (`cookies.get`, `cookies.set`), `dialog` (`dialog.accept`, `dialog.dismiss`), `drag`, `drop`, `emulate`, `evaluate`, `focus`, `forward`, `goto`, `hover`, `media`, `mock`, `press`, `reload`, `screencast` (`screencast.start`, `screencast.stop`, `screencast.isActive`, `screencast.validateFlow`), `screenshot` (`screenshot.image`, `screenshot.pdf`), `scroll`, `select`, `shadow`, `storage` (`storage.clear`), `submit`, `text`, `type`, `upload`, `viewport`, `visible`, `wait`, `waitFor`, and `waitForShadow`.

## Boundary Evolution

Boundaries remain fluid during active development.
Developers and agents MAY expose `src/metal/` operations directly, add new `Mimic.*` combinators, or consolidate internal modules provided they update the Contract Triad in lockstep:

1. **Update Code**: Enforce strict `@dashkite/generic` or schema precondition validation on public entry points, and avoid duplicating defensive checks across internal module hops.
2. **Update Tests**: Add or update boundary precondition rejection tests and postcondition assertions in the corresponding `test/cases/*.coffee` module while keeping `test/index.coffee` as a concise top-level coordinator.
3. **Update Documentation**: Reconcile `docs/interfaces.md` and `docs/reference.md` so every exported combinator and internal boundary remains accurately documented.
