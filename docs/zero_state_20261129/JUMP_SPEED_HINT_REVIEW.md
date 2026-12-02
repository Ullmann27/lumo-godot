# Precision-jump speed assistance: header layout review

## Observed defect and change

The real `300846` Tiefenrausch capture at
`extra/captures/tiefenrausch_precision.png` was inspected directly. The centred
green speed-assistance panel covered most of the tunnel target. The production
UI placed that panel after the reserved general-message row.

The hint now occupies a separate slot in the existing upper HBox when its
measured caption and meter leave sufficient room for the race figures and the
unchanged pause/reset controls. A narrower header stacks the complete caption
above its meter. A very narrow portrait surface gets a short, left-aligned row
immediately below the header and before general messages. All three actual
captions are measured before layout, so the header does not change width when
the speed changes. The control continues to ignore pointer input.

The first real layout run found a fractional-height issue on the dense
2316×904 surface: a 100.354-unit minimum was centred one layout pixel above a
100-unit HBox row. Rounding the passive hint's minimum height upward resolves
that error without reducing any driving target.

Only the hint's drawing/layout and its placement in `kart_island.gd` changed.
The jump prediction, velocity, launch/landing logic and touch input callbacks
are unchanged. Lighting and loop-support changes in the common source are
separate work by the parent and tracks agents.

## Completed verification

`kart_jump_hint_layout_regression.gd` runs the actual production race scene,
the actual built mine aperture metadata and the unchanged gameplay chase
camera. Its approach poses are explicitly placed review fixtures, not a claim
of input-only driving.

The final headless run used Godot 4.6.3 and completed with exit 0 in 10.67
seconds: **879 checks, zero failures**. There were no engine errors or retained
scene/audio resources. The 612 bound source/configuration/test files were
identical before and after the process. The accompanying raw log, result,
observations and before/after SHA256 manifests record that run.

The six surfaces are 1280×720, 640×320, 840×720, 2176×1812, 2316×904 and
904×2316. The latter three use density 2.625 and nonzero physical safe insets.
Each surface exercises the actual slow/good/fast prediction plus the late
ramp pose, producing 24 geometry observations. Assertions check the complete
real caption, meter bounds, real header slot, safe area, projected opening,
48 dp driving targets, unobstructed controls, ignored pointer input and
unchanged speed/velocity after updating the HUD.

The existing mobile-safe-area regression was updated for the intended layout:
an inline hint preserves an already clear minimap; a separate hint row must
still move it. All existing map/notice/control non-overlap assertions remain.
That broader mobile regression has not been rerun as part of this narrow
879-check result.

One intermediate run reached 879 semantic passes while the separate
environment patch was being applied. Its before/after binding correctly
failed, and it is not used as the final candidate proof. The final run was
repeated on unchanged sources. These runs are repair verification, not the
user's later three additional sweeps after full completion.

## Remaining acceptance

This evidence is headless layout and projection proof. It contains no newly
rendered image, Android installation/touch evidence, completed driving laps,
human playtest or measured device frame rate. The parent is coordinating the
actual renderer acceptance of the common lighting/HUD candidate.

The same regression supports `--capture=<directory>` and then requires a real
renderer, saves 24 actual framebuffer PNGs and writes the observations. A
separate `--report=<file>` writes observations in headless mode without
claiming image evidence. A projected opening free of the hint is necessary;
the actual screenshots must still be inspected for visual readability.

The old `lumo-discovery-connections.yml` contains explicit historical blob
pins for `kart_island.gd` and `mobile_safe_area_regression.gd`. It is not treated
as an automatically matching proof of this new candidate. The parent owns
reviewed workflow integration and final source/version pins.
