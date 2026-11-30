# Original skin selection, read-only finding

Source inspected: native `bd7f66bcf20ebe05fcdadf5e751acaf7a90785cf`. No engine was started; GLB JSON/BIN accessors were read directly with Python standard-library code.

All three original actor models contain65 joints including exact `Pelvis` at joint index1 and `Root` at index0. Therefore a missing Pelvis name is not the cause. The primary facial actor is `assets/characters/lumo_facial/Lumo-Facial-Mobile.glb`, SHA256 `e14aea79eb9918f5184c8ded64e8c1343bf71f553772a4f59298ada6862d9524` (8,408,740bytes).

Its21,659-vertex body primitive contains exactly one positive Pelvis influence, of weight0.00020101037807762623. No body vertex reaches0.42; neither eyelid primitive has a positive Pelvis weight. The exact reader used for the recorded successful diagnostic command is preserved as `inspect_original_joint_weights.py`; run it from the exact native checkout to inspect the same original file. The JSON output records the actual HEAD and input SHA256. It intentionally rejects sparse or unsupported normalized accessor formats instead of inventing values.

The examined `_fit_seat_surface` implementation in `scripts/games/kart_production_lumo_seat.gd` requires at least four vertices with summed Pelvis weight at least0.42. Its original source selection therefore cannot produce the required samples for this model. This is an independently measurable source-data/selector mismatch, not evidence of a runtime crash: the routine is also behind the dormant `is_r02()` condition in the examined product.

The original body has99 vertices with Root weight at least0.42 and479 with SpineLower weight at least0.42. These counts do not authorize switching to those joints: they do not identify a real seated contact patch. A replacement contact selector must be derived from the unchanged original skin and actual visible cushion triangles in all required poses, then checked with the unchanged complete collision/contact suite. The existing SeatAnchor-height calculation alone does not measure the cushion surface.

No skeleton, skin weights, pose, seat geometry, registration, collision threshold or runtime code was changed by this finding.
