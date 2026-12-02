# Actual isolated video-test parser check

The exact corrected test (`71bcd8d86418b9772d6219c5c5313936b4d6bc17`) and unchanged visual profile (`c09d479e18075f97af3d2af28ec7e63f0356cfc6`) were checked using the actual official Godot 4.6.3 engine. The runner verifies the engine bytes and version, the exact single assertion change from `642cda7e31c66a9435a8d915bb54a1245af9c624`, and unchanged source bytes before/after.

Actual result: parser exit 0, no error diagnostics. Original version/parser logs, exact runner and complete result are included. This is an isolated parser and source validation, without a product-project import or rendered video run. The real Video QA workflow must still validate the following native commit.

The fixture contained only `fixture-project.godot.txt` copied as `project.godot`, the preceding directory's full before test as `before-kart_video_visual_regression.gd.txt`, full after test as `scripts/tests/kart_video_visual_regression.gd`, and unchanged profile as `scripts/games/kart_visual_grade.gd`.

Exact executed command:

```bash
python3 /tmp/lumo-video-saturation-parser-20261129/verify_parser.py --godot /workspace/scratch/9cef84347a83/lumo-shared-runtime/godot/Godot_v4.6.3-stable_linux.x86_64 --fixture /tmp/lumo-video-saturation-parser-20261129 --output /tmp/lumo-video-saturation-parser-20261129/evidence
```

The central engine path resolved to `/tmp/lumo-shared-godot-20261129/Godot_v4.6.3-stable_linux.x86_64`. These paths describe this actual execution; the runner accepts equivalent explicit `--godot`, `--fixture`, and empty `--output` paths when reproduced.
