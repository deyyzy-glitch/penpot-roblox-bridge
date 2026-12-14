# Captured Penpot export regressions

Seven reduced importer documents come from real exports. The shop also has a separate saved-file input for testing conversion independently of the expected output.

- `store-source.json` contains 18 anonymized Penpot shape records. The test kit packages them into a current-format ZIP with proper checksums, using both stored and compressed entries. The original archive is unnecessary.
- `store-flow.json` is the corresponding direct live export of Store flow with no interactive rules. The two captures share replacement IDs. Compare these independently when conversion changes. Generating the expected document from the converter under test would hide regressions.
- `progress.json`, `verify-actions.json` and `setup-help.json` are subtrees of the compact dark Studio designs. They preserve fractional track geometry, semibold labels, the setup paragraph, its margins and the disclosure artwork. They describe the captured design revision. They do not define the current plugin UI.

- `mine-panel.json`: the Forgotten Mine panel from the colorful Stats window. Captured on 2026-10-24; 17 nodes, eight Fredoka labels with the declared FredokaOne mapping, and three independent image surfaces. Native text values are also replayed through the current exporter in Node tests.
- `svg-chart.json`: the three beveled header bars from the detailed Stats reference study, captured on 2026-10-24. Eight nodes and five image surfaces cover definition-only SVG omission, local negative raster padding, imported fills exposed only through SVG paint, thin stroked paths and tint metadata.
- `machine-icon.json`: the Molder upgrade row, captured on 2026-10-25. Sixteen nodes preserve the actual fractional icon/group/path coordinates, circular backdrop and level badge, plus six image descriptors. Replayed in Studio by `studio-fractional-geometry.luau` to catch cumulative integer truncation and incorrect raster padding.

Project/page/shape IDs are anonymized. Uploaded asset IDs are replaced by `rbxassetid://0`; image bytes, hashes, caches, credentials and original files are excluded. These fixtures exercise conversion/import structure and reimport behavior, **not rendered-pixel accuracy** or Roblox upload/moderation. Synthetic fixtures still cover grids, spans, RichText, tokens and other cases absent from these captures.

To reduce another approved real export, use `node scripts/capture-regression.mjs input.json "Layer name" output.json short-id`, inspect the result, and add assertions for the actual regression. Keep image rendering tests separate.
