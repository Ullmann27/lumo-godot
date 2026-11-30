# Offline Kart opening: source and sequence checkpoint

This is an isolated, incomplete follow-up to native commit
`9616e292c468cea6022351d0eae527248b30d3bf`. It must not replace the accepted
source/PCK/host pin merely because this small probe passed. The new 18-second
action movie has not been produced. No rendered film frame or Android launch
has been accepted.

## Actual source/sequence execution

The unchanged source-bound PCK used for this experiment is 479,107,220 bytes,
SHA256 `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db`.
Working scripts were supplied in a separate, explicit source overlay. The PCK
itself was never changed. The external probe, all three attempt logs and their
machine-readable results are preserved under `source-sequence-probe/`.

| Attempt | Result | Interpretation |
| --- | --- | --- |
| 1 | Exit 1, 1.317 s, 245,588 KiB maximum RSS | Three actual GDScript type-inference errors, and errors in the initial overlay fixture. The inference errors were fixed. |
| 2 | Exit 1, 1.332 s, 264,092 KiB maximum RSS | The owner moved the PCK between attempts; the old path no longer existed. This is a recorded handoff/environment failure. |
| 3 | Exit 0, 2.470 s, 345,148 KiB maximum RSS | `[KartIntroSource] PASS checks=29`; no engine error or leak in this run. |

The passing execution compiled ten working scripts against the actual Godot
4.6.3 PCK and checked the presentation clock: initial black, animated-logo
interval, three-second black interval, six-second playback skip threshold,
pause, blocked-frame handling, waiting for the real menu, crossfade, stationary
or invalid playback clock, and early completion rejection. A player clock is
not a decoded-image counter. Actual frame, media, UI and host checks remain
mandatory. `project.godot`, the logo shader and the Blender authoring script are
recorded sources, not claimed rendered by this probe.

## Start, pause and failure ownership

The Kart owns its full-viewport black layer before it awaits orientation. This
layer is independent of the inset/hideable gameplay safe area. The original
logo and movie use this same owner; the layer is removed on normal completion
and with the scene owner. Menu fading waits for the actual visible menu and a
rendered frame. Genuine return/save errors remain visible above the presentation.

Window focus, application focus, background, global tree pause and the intro's
own presentation pause are separate audio-blocking reasons. Clearing the
intro's reason cannot clear the others. Explicit `kartOpeningFilm=false` and
reduced animation prevent the movie. The host counterpart remains an isolated
review branch; there is no new native host API.

The neutral black engine splash is recorded in `project.godot`; its actual
Android appearance has not yet been verified.

## First CPU scene-transfer attempt

The actual original race scene was assembled at section 0, frame 66. The
snapshot saw 4,721 mesh instances, 4,130 MultiMesh instances and 56,229 posed
original skin vertices. It stopped with exit 1 after 2.571 seconds at
343,616 KiB maximum RSS. No GLB or Blender frame was produced.

The transfer deliberately rejected seven unhandled original shader families
and one custom-data MultiMesh. An empty-array hashing call also raised a real
engine error in this authoring tool. These are open authoring-tool problems,
not an accepted approximate image. The full failed snapshot is preserved as
`source-sequence-probe/snapshot-failed.json.gz`; its uncompressed hash is in the
receipt. Labels and other non-mesh visuals are explicitly inventoried.

The intended CPU output is a declared material/pose transfer of original LUMO
scenes, not native raster equivalence. Original vehicle textures, instance
colors, animation pose and shader-deformed sparks must be carried through
before a representative frame can be judged. Whole-film production still
requires a separate resource slot and review of that first frame.

## Source restoration remains auditable

Checkpoint `3833f6537da2ceeba1b60b82cdbde4181f83e9ee` accidentally contained a
truncated island source and must never be integrated. It remains in history.
Commit `c3ab51d875874667649255946badf54094f8dfc4` restored the complete source
from the original API blob; an independent reviewer inverted its five intended
hunks and obtained the byte-identical 9616 original. This checkpoint adds
bounded lifecycle hunks to that complete source. `full-source-integrity.json`
and the complete island diff document its size, hash and retained functions.

The full native 48-job-plus-PCK acceptance, independent GitLab proof and APK
release requirements remain unchanged and unfulfilled by this experiment.
