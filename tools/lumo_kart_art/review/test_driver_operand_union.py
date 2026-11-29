"""The fleet operand must contain the old and corrected feet and retain its floor."""
import copy
from pathlib import Path
import sys
import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
from build_driver_clearance_spec import convex_operand, operand_union_envelope

old_points = np.asarray([[-0.20, 0.20, -0.60], [-0.10, 0.20, -0.60],
                         [-0.20, 0.28, -0.40], [-0.10, 0.28, -0.40]])
new_points = old_points + np.asarray([0.055, 0.012, -0.020])
old = convex_operand(old_points, "left_footwell", 0.006, 0.020)
new = convex_operand(new_points, "left_footwell", 0.006, 0.020)
combined = operand_union_envelope(old, new)
for point in np.concatenate((old_points, new_points)):
    assert all(np.dot(plane[:3], point) <= plane[3] + 1e-7 for plane in combined["planes"])
assert combined["protected_below_y_m"] == old["protected_below_y_m"]
assert any(np.dot(plane[:3], np.asarray([-0.15, 0.18, -0.50])) > plane[3]
           for plane in combined["planes"]), "Original supporting material below the feet must stay outside the cut"
invalid = copy.deepcopy(new)
invalid["planes"][0][0] *= -1.0
try:
    operand_union_envelope(old, invalid)
except ValueError:
    pass
else:
    raise AssertionError("Incompatible physical coordinate bases must be rejected")
print("[DriverOperandUnion] PASS 3: both real envelopes, retained lower support, incompatible axes rejected", flush=True)
