# Kart Root binding candidate

The existing standalone celebration animates the original Root translation upward. The kart adapter previously restored seated leg rotations and then corrected feet to fixed pedals, while retaining this stand-up Root translation. The original GLB was decoded directly: at the previously captured 0.6-second time, Root moves 26.903805 mm in model space (30.939376 mm at the existing actor scale). Pelvis translation is constant.

This candidate caches only the actual Root pose position after the existing initial `kart_seated` sample and restores that translation after subsequent kart animation samples, clip switches and reduced-motion sampling, before the existing hand/leg IK. It does not modify the original GLB, animation resources, Root rotation/scale, limb proportions, seat/pedal/grip markers, chassis or full geometry verifier. The standalone actor retains its original jump in the celebration clip.

Validation status at this checkpoint: **targeted Godot RED/GREEN NOT RUN**. The new actual-model regression and decoded-channel fixture are prepared. The parent owns integration and the shared engine slot. Source/GLB read-only evidence and prior sample analysis are separate from runtime acceptance.

The regression is intentionally limited to seated Root anchoring, intact original standalone clip, unchanged upper-body gesture and a supporting-hand fixture. It does not establish actual seat upholstery contact, acceptable vehicle geometry, complete 27-pose/24-design BVH, rendering, full GitHub/GitLab gates or game acceptance. Changing the kart pose invalidates earlier pose-specific candidate geometry assumptions; fresh full captures and checks are required before geometric activation.

Pending command once the engine slot is free:

```sh
Godot_v4.6.3-stable_linux.x86_64 --headless --path /isolated/native-worktree --script res://scripts/tests/kart_seated_root_regression.gd -- --output=/fresh/root-regression.json
```

The actual source snapshot and all historical rejected models remain preserved. No production resource is replaced by this candidate.
