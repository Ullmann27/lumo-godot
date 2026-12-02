# Source-bound brake raster coverage for all 24 designs

The existing frozen fleet capture now records rear and side brake-off/on pairs
for every production design and every manual LOD. This produces **288 feedback
images, 144 pairs and 72 rear visibility checks**, in addition to the existing
120 vehicle inspection images and three background images. The renderer report
uses schema **4**; the earlier fourteen-family report cannot satisfy this gate.

The fourteen prepared Meshy families retain their existing original-LOD0
material inventory, mount completeness, vertex and 0.002-metre offset checks.
The ten authored-only designs use the real visible authored LOD0/1/2 mesh and
its actual material slots. Their source geometry does not have prepared mount
metadata, and the capture and validator do not fabricate it. Both paths require
the active rear-lens material to be the vehicle's private brake owner.

Every image pair retains identical camera, pose, mechanical transforms,
geometry, material ownership and projected brake triangles. Actual authored
GLB bytes and lengths are checked against the capture's source hashes. The
existing pixel rule is unchanged: at least 16 changed pixels and at least eight
red-channel increases of eight or more, inside the union of the projected rear
brake triangles. Bright pixels elsewhere in the image cannot satisfy it.
The contact sheets now have eight rows so all 24 designs are included.

## Validation performed

- The capture script parses successfully in the exact Godot 4.6.3 official engine.
- Thirteen targeted Python tests pass. They retain the existing source-binding
  tests and add wrong/missing LOD, incomplete or duplicate fleet, missing mounts,
  changed offsets, disconnected owners, invented authored mounts, pixel threshold
  boundaries and red pixels outside real lamp triangles as rejection cases.
- The separately committed runtime material probe passed all 24 × 3 × 2 cases
  and 2,479 assertions. That result is a runtime contract, not a raster result.

The synthetic images used by Python unit tests only test the validator's
rejection behaviour. They are not vehicle renders or visual evidence.

## Renderer execution remains blocked locally

The local Xvfb binary and its dependencies were available. Xvfb could not create
its display sockets, and an independent Unix-domain socket bind in the test's
own `/tmp` path failed with `PermissionError: [Errno 1] Operation not permitted`.
Godot therefore reported that no X11 or Wayland display could be initialized.

One explicit request to execute the normal render probe outside that restriction
was rejected before execution by the configured approval policy:
`sandbox_approval: false`; escalated permission requests are not permitted.
No workaround was attempted. This is an infrastructure block, not a measured
product or pixel failure. No local 24-design raster acceptance or intro-frame
acceptance is claimed. The final current-source GitHub job and the identical
fresh GitLab job must execute the real renderer gate.

The existing commands remain:

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy \
  --path /absolute/product \
  --script /absolute/harness/scripts/tests/kart_nextgen_fleet_capture.gd -- \
  --output-dir=/absolute/proof/captures \
  --source-sha=<exact-product-commit> --harness-sha=<exact-harness-commit>

python3 tools/art/verify_meshy_feedback_rasters.py \
  --proof-dir=/absolute/proof --source-sha=<exact-product-commit> \
  --source-root=/absolute/product
```

The required markers are `[NextGenFleet] FEEDBACK PASS captures=288` and
`[MeshyFeedbackRaster] PASS designs=24 images=288 pairs=144 rear_visible=72`.
Both commands must exit zero and pass the strict engine-error gate. Side-view
attachment quality and the complete vehicle appearance still need image review;
this pixel gate does not grant Android, driving, audio, hardware or frame-rate
approval.
