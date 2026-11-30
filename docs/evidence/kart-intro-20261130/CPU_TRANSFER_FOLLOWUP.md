# CPU transfer follow-up: implementation, execution still pending

This follow-up is isolated from the canonical native/PCK and Android host.
The 29 passing source/clock checks belong to checkpoint `039fae6d` and its
source receipt. They do **not** validate the changed authoring functions here.
Only Python AST parsing of the two Blender scripts has been performed on this
follow-up. No new Godot, Blender, image or whole-movie run was started.

The failed first snapshot identified concrete missing consumers. The source
now provides explicit transfers for the original vehicle albedo and UVs,
the shader's narrow paint/finish mask, detail atlas and wetness, animated
props/glow, ballistic tyre-spark positions/alpha, and MultiMesh mote phase and
instance color. Blender-side UV procedural patterns are bound to the reviewed
original shader hashes. An unreviewed shader or custom-data consumer still
stops the transfer. No placeholder material counts as a successful render.

The actual original font/text is converted to vector front faces. Original
Label3D outline rasterization is recorded as not transferred. Ramp screen
derivatives use a declared camera-footprint approximation; transparent spark
emission differs from Godot's native additive blending. Cycles lighting is a
separate cinematic renderer. Every receipt retains `native_raster_equivalent:
false`, and no transfer/render receipt can grant native or Android acceptance.

The empty-array hashing bug from the first real attempt is fixed without
ignoring engine errors: empty input now finishes a newly initialized SHA256
context without calling the engine's rejecting empty `update` method.

A separately reviewed UI correction also belongs to this follow-up: the
30-second menu wait notice is set once. A real save failure received before or
after that notice remains visible and cannot be overwritten on the next frame
by the generic readiness message.

Next execution is limited to a fresh source/snapshot attempt and, only if the
transfer succeeds, one resource-measured CPU frame. Full film production is
still pending visual review and an authorized resource slot. The existing
PCK/host build has priority.
