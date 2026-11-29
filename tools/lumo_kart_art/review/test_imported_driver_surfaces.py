"""Prevent imported seams or overlapping LODs from passing as a closed hull."""
from pathlib import Path
import sys

sys.path.insert(0, str(Path(__file__).resolve().parent))
from verify_imported_driver_surfaces import combined_mesh_summary, surface_summary

POINTS = [(0.0, 0.0, 0.0), (1.0, 0.0, 0.0),
          (0.0, 1.0, 0.0), (0.0, 0.0, 1.0)]
FACES = [(0, 2, 1), (0, 1, 3), (1, 2, 3), (2, 0, 3)]


def material_part(faces, shifted_vertex=None):
    points, indices = [], []
    for face in faces:
        for original in face:
            point = POINTS[original]
            if shifted_vertex is not None and original == shifted_vertex:
                point = (point[0] + 0.00003, point[1], point[2])
            indices.append(len(points))
            points.append(point)
    return points, indices


def run():
    split_materials = [material_part(FACES[:2]), material_part(FACES[2:])]
    closed, positions = surface_summary(split_materials)
    if not closed["closed"] or closed["triangles"] != 4 or closed["open_edges"] != 0:
        raise AssertionError("An exact material boundary did not retain its closed tetrahedron")
    if closed["positions_shared_across_material_surfaces"] != 4:
        raise AssertionError("The actual shared material boundary was not recorded")

    perturbed, _ = surface_summary([
        material_part(FACES[:2]), material_part(FACES[2:], shifted_vertex=0)])
    if perturbed["closed"] or perturbed["open_edges"] == 0:
        raise AssertionError("A sub-0.1-mm material seam was wrongly welded closed")

    open_first, _ = surface_summary([material_part(FACES[:2])])
    open_second, _ = surface_summary([material_part(FACES[2:])])
    selected_lods = combined_mesh_summary([open_first, open_second, closed])
    if selected_lods["closed"] or selected_lods["open_components"] < 2:
        raise AssertionError("Separate incomplete LODs closed each other's missing surfaces")
    if combined_mesh_summary([closed]) != closed:
        raise AssertionError("The original one-mesh Comet reference schema changed")
    print("[DriverImportSurfaceGate] PASS 3", flush=True)


if __name__ == "__main__":
    run()
