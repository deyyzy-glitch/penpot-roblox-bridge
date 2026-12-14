# Verification

## Fast regression pass

From the project directory, run `node build.mjs --dev` and `node --test --test-isolation=none tests/*.test.mjs`. The current suite has 366 Node checks. It runs offline using saved inputs, isolated loopback helpers and simulated upload responses. No open Penpot or Studio session, upload key or installed plugin is needed.

| Change | Focused test file | What it exercises |
| --- | --- | --- |
| Saved files | archive-regression.test.mjs | Stored and compressed ZIPs, damaged archives, nested boards, navigation and comparison with the live Store flow export |
| Exporter | design-regression.test.mjs | Real text and geometry, component fields, screen links, shared tokens, 5,000 layers and 64 levels |
| Transfers | transfer-regression.test.mjs | Session expiry, inbox eviction, report isolation, sheet padding pixels and single-icon edits |
| Uploads | upload-regression.test.mjs | Retry safety, concurrent requests, owner isolation, rejected uploads and restart recovery |

The expanded coverage adds 145 Node tests across seven files.

| File | New tests | Coverage |
| --- | ---: | --- |
| board-revisions.test.mjs | 30 | Export, resend, layer rule removal and inbox identity |
| resize-combinations.test.mjs | 25 | Nested constraints, flex eligibility, growing columns |
| image-combinations.test.mjs | 20 | Alpha, trim, tint, slice rails, cached uploads and polling |
| type-and-components.test.mjs | 30 | 15 typography and 15 template cases |
| visual-policy.test.mjs | 15 | Gradients, masking, native groups and smoothing |
| helper-integrity.test.mjs | 15 | Finding validation, tabs, inbox and bundle integrity |
| board-navigation.test.mjs | 10 | Packaged navigation targets, labels and contrast |

Node checks the export and transfer contract. Studio tests exercise actual object identity, locks, property updates and resizing. The local upload tests simulate cloud responses and do not upload assets.

For the four groups together use `node --test --test-isolation=none tests/*regression.test.mjs`. These checks validate capacity boundaries without imposing a machine-specific time threshold. For UI or importer changes also run the [compiled Studio checks](#compiled-studio-ui). The generated place includes 194 checks, including 130 board checks. It needs Studio only. Live font rendering, cloud moderation and sprite seams after Roblox processing require separate visual checks.

## Importer audit regression checks

Run `node build.mjs --dev` first. The browser test reads the generated Penpot plugin and the Studio fixture embeds the generated Studio package.

- `node --test --test-isolation=none tests/*.test.mjs` covers the exporter, active spacing palette, companion handlers, bridge and package. A passing tree test alone cannot prove a skipped shape disappeared from the image.
- `node tests/audit-browser.cjs` uses optional Playwright with Chromium. Set `BROWSER_PATH` to an installed Edge or Chromium executable if needed. The test starts an isolated helper on a temporary port, loads the packaged exporter in a simulated Penpot parent, and checks the actual companion. Inventory goes to Send and Shop goes to Download. It samples the skipped star in both outputs, checks Inventory is still waiting, then removes the star wrapper and checks that Prepare blocks both actions. This requires no Roblox key or live Penpot file.
- `node scripts/create-studio-ui-qa.mjs` includes `studio-audit.luau` in the workflow place described below. It runs the importer against live Studio objects. The fixture resizes a 320 px parent to 400 px, opens a closed template, reimports and checks the script and child references. It resets the local visibility override before comparing equal-count replacement plans, then reopens the panel for flex checks. The layout test starts with an old smooth surface so a leftover third item would be visible in the measurements.
- **Optional visual check.** If a rendering discrepancy is reported, compare the affected masked group's export with its Penpot canvas appearance. A masked composite with a skipped child should report a conflict. An unmasked composite needs unique SVG wrappers around the skipped roots.

`gradient-fixture.mjs` provides the seven source shapes used by `studio-upgraded-gradients.luau`. Pass its document, Importer and Gradient to the test function outside the MCP undo recording. Fifteen checks cover released geometry, PNG fallback, verifier agreement, identity across source type changes, local property protection, explicit restoration, malformed geometry, hard-edge/complex baked stops and legacy documents. `gradient-geometry.test.mjs` covers normalized-to-pixel conversion, reversed/off-center/outside spans, circular versus elliptical geometry, native stop budgets, source immutability, explicit Image mode and layer-control coexistence. New native fills use document version 6.

For visual checks, create the same shapes in Penpot, export their real PNG, import the current exporter document into a temporary ScreenGui, and compare the running-client capture at matching pixel sizes. Include black/white, pastel, three-stop and varying-alpha fills when checking color correction. The Studio verifier checks properties rather than pixel fidelity; keep those claims separate. Image mode is still appropriate for exact appearance or unrepresentable ellipse geometry.

`text-weight-fixture.mjs` and `studio-text-weights.luau` cover per-layer native weight choices. Seven checks run with the existing 2.7.4 importer: source default, editable ExtraBold, mixed RichText, verifier agreement, reset without instance replacement, protected Studio edits, and unchanged Image conversion. Node tests cover source immutability, token precedence, ignored image/covered overrides, validation, file scoping, saved choices, and mode/busy/reset behavior.

`studio-fractional-geometry.luau` takes Importer and the captured `machine-icon.json` fixture. Three live Studio checks compare every child’s absolute position and size to its authored fractional geometry, check padded image surfaces, and verify identity-preserving reimport and verifier agreement. Integer UDim offsets cannot represent these values directly; the importer stores the fractional remainder in scale. At the authored parent size coordinates are exact; when resizing, only that remainder (at most half a design pixel per component) scales with the parent.

`surface-render.html` is a browser regression for own-surface backgrounds. Serve it at `/` with the current `penpot/image-editor.js` at `/image-editor.js`, then click **Run render checks**. It compares every rendered pixel against a child-free gradient/stroke/rounded-clip reference, removes nested child graphics and external font declarations belonging to removed text, rejects unidentifiable surfaces, and retains dependency checks for intentional subtree exports and external images. Exporter tests separately prove that own-surface containers never accept an unchecked subtree PNG. These checks complement the Studio verifier, which inspects object state and cannot recognize duplicated lettering baked into image pixels.

`studio-gradients.luau` takes the built Importer, source Gradient module and verifier fixture. Eleven checks cover sample limits, authored stops, endpoint extension, transparency, source immutability, constant colors, native import integration, verification, idempotence and local edits. `studio-layer-controls.luau` takes Importer, the verifier fixture and horizontal grid fixture; its thirteen checks cover unresolved mappings, clone ownership/content, Layout mode, stable references, revision confirmation, retirement, skip/restore, metadata verification and grid templates. Run outside MCP undo recordings in a disposable sandbox.

`layer-modes.test.mjs` exercises export semantics and unsafe override rejection; `layer-editor.test.mjs` checks persistence, file scoping, stale selection responses, busy state and literal layer names. `build.test.mjs` verifies support modules survive packaging, including Luau dollar patterns.

`grid-fixture.mjs` and `studio-grids.luau` cover the opt-in native grid path. The 19 Studio checks cover default-off behavior, padded row/column placement, spatial ordering despite paint order, idempotence, verifier compatibility, on/off/on identity preservation, safe rejection of irregular/effected cells, invalid metadata, local additions after disabling layout, and both captured real exports. `real-fixtures.test.mjs` runs four Node regressions against the reduced real captures under `fixtures/real`; the fixture README documents provenance and exclusions.

`verifier-fixture.mjs` and `studio-verifier.luau` exercise the read-only post-import verifier. Pass the fixture's document and Importer to the test function outside an MCP recording. Its 18 Studio checks cover clean imports, known font substitutions, old imported fonts, local edits and locks, missing/duplicate/wrong-class objects, parenting, empty and unresolved image references, expected versus new overlaps, user objects, unchanged instance state, duplicate wrappers, and visible versus hidden text overflow. The sandbox is removed after testing. A Studio UI-host smoke check additionally exercises loading the document, verifying the selected import, and rendering finding rows.

Run all Node tests with `node --test --test-isolation=none tests/*.test.mjs`.

For the visual slice editor, run `node tests/slice-editor-server.mjs` and open `http://127.0.0.1:43134/`. **Run regression checks** covers opt-in controls and source pixels, suggestions, live preview/field/guide synchronization, keyboard direction and steps, clamping, invalid-input rejection before processing, applied metadata and scale, narrow panels, and removing slicing. Also drag each guide with a real pointer, check narrow/wide panels and both appearances. The fixture uses generated artwork, a mock processing response and no upload credentials; Studio and Penpot are not required. Stop the fixture server afterward.

The same browser checks also cover linking opposite borders in either direction, axis independence, linked bounds, unlinking without geometry changes, and resetting only slice guides while keeping styling, links and unapplied state.

The fixture server also hosts `http://127.0.0.1:43134/layers` for optional button suggestions. Four browser checks exercise conservative suggestions, accept/dirty state, persisted dismissal, busy controls and reverting to defaults. Node layer-editor/layer-mode tests additionally cover naming exclusions, per-file persistence, parent suppression, existing modes and behavior tags, boolean validation and the unchanged exported button contract. No Penpot or Studio connection is required.
Include `tests/image-tools.test.mjs` for mask deduplication, alpha-preserving dilation, bounded silhouette blur, processed previews and portable glow payloads.

`studio-advanced-fixture.mjs` creates mixed text, aliases, themes and image-control metadata. Pass Importer and its document to `studio-advanced.luau`. Its eight checks cover RichText escaping/content, tint/glow/slice descriptors, opt-in module generation, aliases, locks, nested import isolation, retained user scripts and invalid metadata. The sandbox is removed afterward.

Runtime verification: import that fixture into a separate blank place, start Play, require its Penpot Theme module from the client and apply Dark. Check the panel color and the RichText label's ContentText. No uploaded test image is required for the text/theme check.

`studio-regression.luau` accepts the Importer module and a dashboard export with the names created by create-penpot-fixture.js. It covers native creation, idempotence, references, scripts, overrides, locks, removal/restoration, class confirmation, separate sources, missing images, invalid data, resize constraints, nested imports and rollback. Its sandbox is removed after the run.

`feature-fixture.mjs` exports a synthetic version-2 document with an editable heading, native opacity group, scrolling container and open/close panel actions. Pass that JSON document and Importer to `studio-features.luau`. The seven checks create and remove their own ScreenGui sandbox. Importer requires its sibling Behaviors ModuleScript.

When running through a Studio connector that owns an undo recording, schedule the test function with task.delay(1, ...), then read its result in a later command. Run tests in a separate unpublished place.

`quality-fixture.mjs` creates a version-3 document. Pass Importer, that document and Assets to `studio-quality.luau`. Its 11 checks cover native effects, capability fallback, unused-upload filtering, report accuracy, wrapping order, space distribution, fill resizing, smooth image descriptors, mode switching, user references and invalid metadata. The test removes its sandbox.

Browser verification should render circular/smoothed/unequal/inner-stroked corner images, decode their PNG pixels through the helper, then prepare and send a fixture through the actual companion UI. Confirm the portable bundle contains smooth pixel payloads and slice metadata. This requires no Roblox asset upload.

For runtime verification, import the feature fixture into StarterGui, start Play, click the Open and Close buttons, and scroll Inventory. Expected: panel starts hidden, opens and closes on activation, and the scroll canvas extends beyond its viewport. The runtime controller uses only imported source-owned metadata.

### Compiled Studio UI

The current runner uses `studio-boards.luau` to exercise the packaged boards, search, settings, layout, template fields, model previews, import, reimport and verification. The older `studio-ui.luau` and `studio-ui-layout.luau` target the retired interface. Live resize tests use a transparent CanvasGroup because an invisible parent can leave Studio reporting stale child positions. The audit mounts the packaged Inspector against the same board controls as the plugin.

The same runner loads `studio-replay.luau` and the [captured designs](fixtures/real/README.md). Each replay gets a disposable offscreen host. The scripts compare a real compressed shop archive with the live export, exercise replacement approval, source identity, locked properties, skipped layers, retained scripts and read-only verification, then remove the host. A failing case reports the fixture or behavior by name.

Build first because the place generator embeds the existing compiled `PenpotRoblox.rbxmx`.

```sh
node build.mjs
node scripts/create-studio-ui-qa.mjs
```

Open the generated `.qa/StudioUI.rbxlx` in Studio and run the following in its Command Bar. The importer opens an undo recording of its own. Invoking this workflow directly inside an MCP undo recording can fail with “Cannot begin undo recording.”

```luau
local harness = require(game.ServerStorage.PenpotQA.Harness)
harness.run()
```

Read the pass count and any named failures in Output. Compare the rendered result with the original design.

### Companion preview

Companion interface preview: run node tests/companion-preview-server.mjs and open http://127.0.0.1:43136/. It runs the actual companion against an isolated real helper and a synthetic Penpot parent, without an upload key. Check Prepare, Send, portable bundle, Layers selection/search/weights and image switching/apply. Run interface checks at normal and short panel heights for all five pages in both appearances. Stop the server afterward; this does not replace the installed helper or modify a Penpot file.

Compact companion: the preview fixture now checks 320, 420 and 624 pixel widths at short and normal heights in both appearances. It checks all five pages, logo/title alignment, overflow and bottom-action ordering. Connection regressions cover checking/offline/reconnection, keeping a prepared design after recovery, and optional upload-status failures. The helper serves the logo and image-layout stylesheet through its existing explicit static allowlist.
