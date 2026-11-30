# Exact visible surface acquisition

The previous fleet probe called `Mesh.get_faces()`. In the official Godot 4.6.3 source, this routes through `generate_triangle_mesh()` to `TriangleMesh::create`; every stored helper-mesh vertex is snapped to 0.0001 source units. It is not an exact copy of the visible render vertex buffer. Primary sources:

- https://github.com/godotengine/godot/blob/4.6.3-stable/scene/resources/mesh.cpp — blob 9c3ba7df8ba4ba864e93eb4f60e2828cb8477a54.
- https://github.com/godotengine/godot/blob/4.6.3-stable/core/math/triangle_mesh.cpp — blob 3b24b351eaa6420a01a7d96ac8846907bbbb364e.

The new helper reads every existing surface via `surface_get_arrays`, expands its original indices and preserves delivered float32 positions. Indexed and unindexed triangles and triangle strips retain the engine's exact winding. No material, component, tiny triangle or degenerate connector is filtered. Invalid input fails explicitly. The existing node visibility, LOD selection, transforms, original full-skin acquisition and canonical BVH verifier are unchanged. Capture metadata records the method, source surface counts and actual position-buffer SHA256.

Sixteen real Godot 4.6.3 checks pass, including an actual `get_faces()` collapse of distinct 20-micrometre vertices, exact indexed/unindexed multi-surface capture, both strip modes, retained degenerate source triangles and explicit rejection of invalid indices, incomplete triples, non-finite positions and unsupported point geometry. An initial typed-array conditional in the new strip implementation failed during the probe; the implementation now selects three integer indices directly. The failed and successful probe logs are retained separately.

The previous Original27 result (117 violations) and the V2 ResourceLoader result (18 open-component violations) remain historical observations produced by the old rounded method. They do not establish that all prior violations were acquisition artifacts. Both original and candidate must be captured and verified again using the same corrected method. At this checkpoint those repeated full 27-pose results are still running.

V2 is separately rejected for production appearance: original/V2 CPU model renders show excessive seat and rear-body removal. Even a future geometric PASS will not authorize this raw Boolean model for production. Component-preserving form repair and complete native/render acceptance remain required.
