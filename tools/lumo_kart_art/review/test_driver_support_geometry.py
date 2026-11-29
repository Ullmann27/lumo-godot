"""Reject missing supports, nominal-only points, and hovering soles on real triangles."""
import copy
import importlib.util
from pathlib import Path

from mathutils import Matrix, Vector

spec = importlib.util.spec_from_file_location("tail_gate", Path(__file__).with_name("verify_tail_fleet.py"))
gate = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gate)

vertices = [Vector(v) for v in [
    (-.12, -.05, -.12), (.12, -.05, -.12), (.12, 0, -.12), (-.12, 0, -.12),
    (-.12, -.05, .12), (.12, -.05, .12), (.12, 0, .12), (-.12, 0, .12)]]
faces = [(0, 2, 1), (0, 3, 2), (4, 5, 6), (4, 6, 7),
         (0, 1, 5), (0, 5, 4), (2, 3, 7), (2, 7, 6),
         (0, 4, 7), (0, 7, 3), (1, 2, 6), (1, 6, 5)]
geometry = {"pad": (vertices, faces, gate.components(vertices, faces))}
skin = [Vector((-.2, .003, 0)), Vector((.2, .003, 0)), Vector((0, .008, .5))]
entries = [{"part": part, "points": [list(point)], "distance_m": gap}
           for part, point, gap in zip(["Pedal_L", "Pedal_R", "SeatCushion"], skin, [.003, .003, .008])]
pieces = [{"node": "SprungBody/DriverCockpit/" + part, "geometry": "pad",
           "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, point.x, 0, point.z]}
          for part, point in zip(["Pedal_L", "Pedal_R", "SeatCushion"], skin)]
pieces.append({"node": "SprungBody/DriverCockpit/FootwellFloor", "geometry": "pad",
               "transform": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, -.1, 0]})
sample = {"phase": "seated", "pieces": pieces, "physical_support": {
    "active": True, "up": [0, 1, 0],
    "sole_skin": {"active": True, "changed_vertices": 100,
                  "original_surface_data_preserved": True, "maximum_weight_sum_error": 0},
    "feet": entries[:2], "seat": entries[2]}}
assert not gate.verify_physical_support(sample, skin, geometry)["failures"]

missing = copy.deepcopy(sample)
missing["pieces"] = [p for p in missing["pieces"] if not p["node"].endswith("/Pedal_L")]
assert gate.verify_physical_support(missing, skin, geometry)["failures"]

fake = copy.deepcopy(sample)
fake["physical_support"]["feet"][0]["points"][0][0] += .02
assert any("not an actual evaluated skin vertex" in e
           for e in gate.verify_physical_support(fake, skin, geometry)["failures"])

hover = copy.deepcopy(sample)
hover_skin = [p.copy() for p in skin]
hover_skin[0].y = .06
hover["physical_support"]["feet"][0]["points"] = [list(hover_skin[0])]
hover["physical_support"]["feet"][0]["distance_m"] = .06
assert any("gap outside" in e for e in gate.verify_physical_support(hover, hover_skin, geometry)["failures"])

turned = copy.deepcopy(sample)
rotation = Matrix.Rotation(.31, 3, "X") @ Matrix.Rotation(-.17, 3, "Z")
offset = Vector((2, 3, -1))
for piece in turned["pieces"]:
    old = Vector(piece["transform"][9:])
    columns = rotation.transposed()
    piece["transform"] = [v for col in columns for v in col] + list(rotation @ old + offset)
turned_skin = [rotation @ point + offset for point in skin]
turned["physical_support"]["up"] = list(rotation @ Vector((0, 1, 0)))
for entry, point in zip(turned["physical_support"]["feet"] + [turned["physical_support"]["seat"]], turned_skin):
    entry["points"] = [list(point)]
assert not gate.verify_physical_support(turned, turned_skin, geometry)["failures"]
print("[DriverSupportGate] PASS 5")
