# Research credits

These projects and references helped shape Penpot Bridge or informed ideas we explored. This is a list of design references, not bundled dependencies or a list of shipped features. For adapted code and bundled software, see [Third-party notices](../THIRD-PARTY-NOTICES.md).

## Design files and reimport

- [Penpot to Godot](https://github.com/mightymochi/penpot-to-godot) was a reference for reading saved Penpot archives, working with individual boards, and offering image sizing controls.
- [Unreal Engine’s Datasmith reimport workflow](https://dev.epicgames.com/documentation/unreal-engine/datasmith-reimport-workflow-in-unreal-engine) was a reference for preserving local edits when a source design changes.

## Reusable UI, layouts, and navigation

- [FigForge](https://github.com/havokentity/FigForge) and [Defold GUI templates](https://defold.com/manuals/gui-template/) informed the research on mapping design elements to reusable components and setting different values for each instance.
- [Design2UMG](https://github.com/DiracSea12/Design2UMG) was a reference for grid spans and child sizing in Unreal layouts.
- [Figma2UMG](https://github.com/Buvi-Games/figma2umg) was a reference for switching between panels.
- [Godot’s TextureProgressBar](https://docs.godotengine.org/en/stable/classes/class_textureprogressbar.html) was a reference for separating a meter’s track, fill, and foreground artwork.

## Images and performance

- [Unity Sprite Atlas](https://docs.unity3d.com/6000.0/Documentation/Manual/class-SpriteAtlas.html) was a reference for packing small images together.
- [FigmaToUnity](https://github.com/natsu1211/FigmaToUnity) was studied for using hashes to detect changes and avoid repeating work.
- [Figlo](https://github.com/astrorehan/figlo) was studied for image optimization. Bridge uses its own transparent-edge crop rather than Figlo’s resampling code.
- [GPU Gems: Broad-Phase Collision Detection](https://developer.nvidia.com/gpugems/gpugems3/part-v-physics-simulation/chapter-32-broad-phase-collision-detection-cuda) was background reading for using a spatial grid to narrow down overlap checks.

## Visual review

- [Chromatic’s diff inspector](https://docs.chromatic.com/docs/diff-inspector/) was a reference for comparing rendered views and highlighting visual differences.

Thanks to the maintainers and contributors who made these projects and documentation available.
