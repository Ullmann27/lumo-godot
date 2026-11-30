# Isolated intro source checkpoint — not an accepted product

Base product: `9616e292c468cea6022351d0eae527248b30d3bf`
(tree `52cad126b397c48ee0cba916d00aaa2f2acaf3e0`).

This isolated branch preserves written sources after the execution environment
became unavailable before the first test or render. It must not be activated or
presented as a completed intro. The new referenced
`assets/kart/track_stage/clips/lumo_kart_action_v1.ogv` is not yet produced.
No engine, render, Android or complete native acceptance is asserted here.

Implemented working source: black boot cover and clear-color restoration;
preserved retry/error UI; original logo animation; three-second black pause;
skip unlocked by actual player position after six action seconds; focus/pause,
audio preferences and menu preparation before the image/sound crossfade.
Explicit `kartOpeningFilm=false` takes precedence over the internal force option.

Authoring source defines three original course sections, original production
vehicles and the original rigged Lumo, relative order changes and drift states.
These are cinematic staging controls, not a claim of physics-driven gameplay
or a substitute for existing vehicle/geometry tests.

Inspected original media:
- windwerk_auftakt.ogv: 6.0 s, 1280×720, 24 fps, 144 frames, no audio stream;
  SHA256 3495cb32cb18735887da8a756f3037e2e4f235c58112c56bb8f46babd2e22adb.
- jungle_emerald_3600.ogv: 6.5 s, 1280×720, 30 fps, 195 frames, no audio stream;
  SHA256 9a1e6f23a9cdab5d5df798e656743c0d4081f620af8d56b19057e275b753b19e.
- winter_sprint.ogv: 6.5 s, 1280×720, 30 fps, 195 frames, no audio stream;
  SHA256 93a1a4d821bb203f898d4142f32c76aabf697bb5c27f4618496e252317e888dd.

The first clip has three cars but fixed relative order and no actual drift
state in its generator. The other two inspected contact sheets contain no cars.
They do not establish the new requested opening.

Remaining before integration: real representative source-scene render and
resource measurement, complete offline action movie and motor/gear audio,
media and lifecycle regression execution, existing full native gates and the
actual Flutter/Android launch path. No display-permission retry, paid service
or replacement release pipeline is authorized by this checkpoint.

Official API checks:
- https://docs.godotengine.org/en/4.6/tutorials/shaders/shader_reference/canvas_item_shader.html
- https://docs.godotengine.org/en/4.6/classes/class_videostreamplayer.html
- https://docs.godotengine.org/en/4.6/classes/class_renderingserver.html
- https://github.com/godotengine/godot/blob/4.6.3-stable/modules/gltf/gltf_document.cpp

## Rejected first checkpoint and correction

Checkpoint `3833f6537da2ceeba1b60b82cdbde4181f83e9ee` contains a truncated
`kart_island.gd` copied from an oversized execution response. It must never be
integrated. The follow-up reconstructs that file from the complete original
9616 GitHub blob and reapplies exactly five explicit intro hunks. Reversing
those hunks reproduces the full original byte-for-byte. The recorded source
inspection covers every modified pre-existing product file. This corrects the
source-transfer defect; it does not replace engine or media validation.

The independent static review also identified remaining lifecycle work:
orientation/safe-area can outlive the router's cover; the intro must retain a
full-viewport black cover until its real visual surface is ready. Audio must
pause for exactly the same focus/tree states as the film. Player time is a
playback clock, not a count of successfully decoded images. These open points
are not described as completed acceptance here.
