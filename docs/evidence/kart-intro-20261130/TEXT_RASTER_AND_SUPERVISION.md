# CPU film authoring: glyph transfer and supervised handoff

This follow-up responds to the actual rejected snapshot in `source-snapshot-followup/`. The immutable input remains native `9616e292c468cea6022351d0eae527248b30d3bf`, PCK SHA256 `4437edc584debcc1b1093d968bdc79a561d632fe0840797ab054ad36aaa9b2db`. It does not modify any original game asset, fleet geometry, driver, runtime gain or platform acceptance gate.

## Actual fault and correction

`TextMesh` contour conversion emitted three triangulation and six convex-decomposition errors. The process still returned zero and the explicit GDScript failure list stayed empty. The external observing runner correctly rejected that run. The previous standalone Blender entrypoint did not independently bind/check that outer log; that handoff is now closed in source.

`capture_cpu_snapshot.py` is the bounded supervisor for the existing authoring exporter. It verifies the actual candidate PCK, source sidecar/inventory and reviewed Godot4.6.3 executable, requires a fresh output and private empty working/profile directory, preserves exact authoring inputs and the complete process log, enforces a maximum120-second capture, then rechecks every original input. A positive receipt requires the exact completion marker, zero process exit, no timeout, no engine errors/warnings/leaks, the expected section/frame/source, and the actual GLB hash. The stated two-GiB available-memory reservation covers this single measured snapshot stage;512MiB free output is separately required. These are conservative reservations, not a guarantee for a complete movie.

`render_action_snapshot.py --snapshot <supervised-output>` now requires that receipt and independently rehashes all bound files and scans the original log. An old unsupervised directory or a zero-exit/error-containing export is rejected before Blender import/render. The receipt is a local authoring execution record, not a signed provider attestation or product release approval.

## Original-font transfer

`label_raster_transfer.gd` replaces contour triangulation with the original TextServer shaping, original glyph-cache images, actual outline/fill colors, line spacing/alignment, offsets, direction and automatic translation. It uses the same original font resources. Missing glyphs/cache images, unsupported material overrides and unsupported projection/depth behavior fail explicitly. The outline and fill are composited into a single actual glyph image, avoiding coplanar outline planes in the CPU renderer.

The layout equations and glyph dictionary fields were checked against the official Godot4.6.3 sources:

- https://github.com/godotengine/godot/blob/4.6.3-stable/scene/3d/label_3d.cpp — blob `a55b9dc902dca2ee11d642fe03c48708f8cce350`.
- https://github.com/godotengine/godot/blob/4.6.3-stable/servers/text/text_server.cpp — blob `5514ec957f4555af4c4c209e3faf5df92201eec0`.
- https://github.com/godotengine/godot/blob/4.6.3-stable/scene/resources/material.cpp — blob `42f09aa397bef822a0c6e06fd556c62f8979613a`.
- https://docs.godotengine.org/en/4.6/classes/class_textserver.html documents `font_get_texture_image` as access to the font cache image data.

This is still an explicit CPU raster transfer: MSDF alpha is evaluated at an atlas-texel footprint and bilinearly resampled at2× glyph resolution, not at the native camera-dependent shader footprint. Priority/depth-prepass and Cycles transparent compositing differ from native raster behavior. `native_raster_equivalent` remains false. No font is substituted and no original text is silently dropped.

## Verification boundary

Three Python source files passed AST parsing. Ten small real Python fixture tests passed, including the exact exit-zero/native-error failure mode, warnings/leaks, changed GLB, missing completion, timeout/nonzero exit, source mismatch, duplicate/missing evidence, symlink artifacts and old unsupervised exports. Fixtures are explicitly synthetic and do not claim a Godot execution.

The new glyph transfer and supervisor have not yet run in Godot. No new engine/Blender process was started after the bounded source/snapshot slot. A successful actual glyph snapshot and an independently inspected representative rendered frame are still required before full film production. The18-second action film, actual media decoding, audio mix/crossfade and Flutter/Android opening acceptance remain unfinished.

## Subsequent source-only API/semantic review

The23 TextServer calls in `a427dbc2` were independently checked against the exact4.6.3 class XML; all are public methods. This verifies API availability, not successful execution. `text-api-review.json` records the roster.

A subsequent read of the original engine found and corrected three source-level differences: the fallback lookup now checks the actual project/default themes along the native Label3D inheritance chain before the same engine fallback; language selection now respects the actual TranslationDomain locale override; and any implicitly selected OS font outside `Font.get_rids()` is rejected rather than silently entering the original-font snapshot. Null interfaces, fonts and font caches remain explicit failures.

The glyph/outline composition now uses a linear-color floating-point image and converts back to an sRGB export image. This follows the source-color intent of the original StandardMaterial3D inputs for the Cycles transfer and avoids nonlinear outline blending. Bilinear resampling avoids Lanczos alpha overshoot. Native camera-dependent antialiasing, compatibility-renderer blending and depth/prepass behavior are still not claimed equivalent.

Additional exact-engine sources checked: `scene/resources/font.cpp` blob `d962c979f99602db4480a860d19ca76ae9b0a848`, `core/object/object.cpp` blob `af26407a73cac03fe42a40fcbfcf8b8bacab2192`, `scene/theme/theme_db.cpp` blob `f0cf9393ddf5520a7375534f71cf07999ddefa96`, and `core/io/image.cpp` for float-image alpha composition. These changes remain unexecuted in Godot. The earlier33 source checks and10 Python contract fixtures are not a runtime result for these new glyph changes.
