"""Declared Cycles translations of reviewed original LUMO shader fragments.

This is film authoring, never native raster equivalence. Godot's vertex stages
are sampled in scene_snapshot.gd. Here the original UV patterns, atlas, colors,
roughness and emission are retained. Screen-space fwidth on the ramp is a
documented camera-footprint approximation in this different renderer.
"""
from __future__ import annotations

from pathlib import PurePosixPath
import math

REVIEWED_SHADERS = {
    "kart_windwerk_deck.gdshader": "644c977c3a5e04b6d26a39a34dc2d9f86048970b2c9173f2d9fc0673d4dda4aa",
    "kart_ramp_surface.gdshader": "4b0f9595d7069f0fedd2f343a0a93d3c9b7b546d8b57fba38155932992e145b2",
    "kart_meshy_paint.gdshader": "ac6a787b825f8dd552d65922b7e2d7d8ec540b96f415e036cc3aba72a57ee0e3",
    "kart_tyre_sparks.gdshader": "1329923060f63dee32109926de6a5aad6ed1a2dafe9f440723dd4c67044b676f",
    "kart_detail_props.gdshader": "66f530006bf2062b68b492682186c5893c012071bf16d4ae8637701f2a8b3d46",
    "kart_detail_glow.gdshader": "130649226ed8024106e4825c90ff952a0bc3816180f36ddec633c564649a4775",
    "kart_detail_decal.gdshader": "c091fa93a1e1bc78611d2b6005dc9b7b15be0d9b13f424080bba54f177d06611",
    "kart_spectacle_flow.gdshader": "ea62178345549cf4dc94fe3934fb7e4cf4bd0ad2220b40c7c8a4aaedc2df2f79",
}


def linear_color(value):
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
                 for c in value[:3])


class Graph:
    def __init__(self, material):
        self.nodes = material.node_tree.nodes
        self.links = material.node_tree.links

    def node(self, kind):
        return self.nodes.new(kind)

    def put(self, socket, value):
        if hasattr(value, "is_output"):
            self.links.new(value, socket)
        else:
            if socket.type == "VECTOR" and hasattr(value, "__len__"):
                value = value[:3]
            socket.default_value = value

    def value(self, socket):
        return socket.links[0].from_socket if socket.is_linked else socket.default_value

    def op(self, operation, *values):
        node = self.node("ShaderNodeMath")
        node.operation = operation
        for socket, value in zip(node.inputs, values):
            self.put(socket, value)
        return node.outputs[0]

    def add(self, a, b): return self.op("ADD", a, b)
    def sub(self, a, b): return self.op("SUBTRACT", a, b)
    def mul(self, a, b): return self.op("MULTIPLY", a, b)
    def div(self, a, b): return self.op("DIVIDE", a, b)
    def abs(self, a): return self.op("ABSOLUTE", a)
    def sin(self, a): return self.op("SINE", a)
    def floor(self, a): return self.op("FLOOR", a)
    def fract(self, a): return self.op("FRACT", a)
    def mod(self, a, b): return self.sub(a, self.mul(b, self.floor(self.div(a, b))))
    def maximum(self, a, b): return self.op("MAXIMUM", a, b)
    def minimum(self, a, b): return self.op("MINIMUM", a, b)
    def clamp(self, a, lo=0.0, hi=1.0): return self.minimum(hi, self.maximum(lo, a))
    def step(self, edge, value): return self.sub(1.0, self.op("LESS_THAN", value, edge))

    def smooth(self, lo, hi, value):
        t = self.clamp(self.div(self.sub(value, lo), self.sub(hi, lo)))
        return self.mul(self.mul(t, t), self.sub(3.0, self.mul(2.0, t)))

    def mix(self, a, b, factor):
        return self.add(a, self.mul(self.sub(b, a), factor))

    def mix_color(self, a, b, factor):
        return tuple(self.mix(x, y, factor) for x, y in zip(a, b))

    def scale_color(self, color, factor):
        return tuple(self.mul(c, factor) for c in color)

    def rgb(self, color):
        node = self.node("ShaderNodeCombineXYZ")
        for socket, value in zip(node.inputs, color): self.put(socket, value)
        return node.outputs[0]

    def components(self, value):
        node = self.node("ShaderNodeSeparateXYZ")
        self.put(node.inputs[0], value)
        return tuple(node.outputs)

    def godot_uv(self, index=0):
        node = self.node("ShaderNodeUVMap")
        node.uv_map = "UVMap" if index == 0 else f"UVMap.{index:03d}"
        x, y, _ = self.components(node.outputs[0])
        # The installed glTF importer applies v = 1 - v. Godot's exporter
        # writes its source UV unchanged; invert this for shader equations.
        return x, self.sub(1.0, y)

    def principled(self, *, fresh=False):
        if fresh:
            self.nodes.clear()
            pbr = self.node("ShaderNodeBsdfPrincipled")
            output = self.node("ShaderNodeOutputMaterial")
            self.links.new(pbr.outputs[0], output.inputs["Surface"])
            return pbr
        pbr = next((n for n in self.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if pbr is None: raise ValueError("Original imported PBR graph is missing")
        return pbr


def windwerk(graph):
    pbr = graph.principled(fresh=True)
    u, d = graph.godot_uv()
    x = graph.abs(u)
    bridge = graph.mul(graph.step(1265.0, d), graph.sub(1.0, graph.step(1460.0, d)))
    station = graph.maximum(graph.sub(1.0, graph.step(185.0, d)), graph.step(2720.0, d))
    slate = graph.mix_color((.105, .178, .20), (.20, .123, .073), station)
    row = graph.floor(graph.div(d, 3.6))
    stain = graph.fract(graph.mul(graph.sin(graph.add(graph.mul(row, 54.67), graph.mul(graph.floor(graph.div(graph.add(u, 8.0), 2.4)), 15.7))), 1432.58))
    slate = graph.scale_color(slate, graph.add(.93, graph.mul(stain, .13)))
    joint = graph.sub(1.0, graph.smooth(.012, .055, graph.abs(graph.sub(graph.mod(graph.add(d, .02), 3.6), .05))))
    slate = graph.mix_color(slate, graph.scale_color(slate, .67), joint)
    slate = graph.mix_color(slate, (.13, .24, .25), graph.mul(bridge, .45))
    stripe = graph.sub(1.0, graph.smooth(.07, .11, graph.abs(graph.sub(x, 6.65))))
    inlay = graph.sub(1.0, graph.smooth(.025, .065, graph.abs(graph.sub(x, 4.95))))
    verge = graph.smooth(6.92, 7.08, x)
    slate = graph.mix_color(slate, (.83, .69, .29), stripe)
    slate = graph.mix_color(slate, (.45, .55, .53), graph.mul(inlay, .8))
    verge_color = graph.mix_color((.15, .45, .40), (.90, .79, .52), graph.step(3.0, graph.mod(d, 6.0)))
    slate = graph.mix_color(slate, verge_color, verge)
    rivet_x = graph.sub(x, 6.33)
    rivet_y = graph.sub(graph.mod(graph.add(d, .25), 1.8), .25)
    radius = graph.op("SQRT", graph.add(graph.mul(rivet_x, rivet_x), graph.mul(rivet_y, rivet_y)))
    rivet = graph.sub(1.0, graph.smooth(.05, .095, radius))
    graph.put(pbr.inputs["Base Color"], graph.rgb(graph.mix_color(slate, (.71, .63, .39), rivet)))
    graph.put(pbr.inputs["Roughness"], graph.mix(.88, .54, graph.maximum(inlay, rivet)))


def cell_noise(graph, x, y):
    x, y = graph.fract(graph.mul(x, .1031)), graph.fract(graph.mul(y, .11369))
    dot = graph.add(graph.mul(x, graph.add(y, 33.33)), graph.mul(y, graph.add(x, 33.33)))
    x, y = graph.add(x, dot), graph.add(y, dot)
    return graph.fract(graph.mul(graph.add(x, y), x))


def ramp(graph, values, camera, height):
    pbr = graph.principled(fresh=True)
    x, y = graph.godot_uv()
    camera_data = graph.node("ShaderNodeCameraData")
    geometry = graph.node("ShaderNodeNewGeometry")
    dot = graph.node("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    graph.put(dot.inputs[0], geometry.outputs["Normal"])
    graph.put(dot.inputs[1], geometry.outputs["Incoming"])
    footprint = graph.div(graph.mul(camera_data.outputs["View Distance"], 2.0 * math.tan(camera.data.angle_y / 2.0) / height), graph.maximum(.1, graph.abs(dot.outputs["Value"])))
    width = graph.maximum(.003, footprint)
    near_grain = graph.sub(1.0, graph.smooth(.024, .065, width))
    grain = graph.sub(cell_noise(graph, graph.floor(graph.mul(x, 19.0)), graph.floor(graph.mul(y, 19.0))), .5)
    grit = graph.sub(cell_noise(graph, graph.floor(graph.add(graph.mul(x, 5.5), 3.0)), graph.floor(graph.add(graph.mul(y, 5.5), 3.0))), .5)
    tread = graph.abs(graph.sub(graph.abs(x), 1.8))
    rubber = graph.mul(graph.op("EXPONENT", graph.mul(-3.8, graph.mul(tread, tread))), graph.add(.77, graph.mul(.23, graph.sin(graph.add(graph.mul(y, 1.45), graph.mul(x, .47))))))
    panel = graph.fract(graph.div(y, 2.6))
    joint = graph.sub(1.0, graph.smooth(.009, graph.add(.013, graph.mul(width, .46)), graph.minimum(panel, graph.sub(1.0, panel))))
    kerb = graph.sub(float(values["half_width"]), graph.abs(x))
    edge = graph.mul(graph.smooth(.06, graph.add(.06, width), kerb), graph.sub(1.0, graph.smooth(.17, graph.add(.17, width), kerb)))
    last = graph.sub(1.0, graph.smooth(.18, graph.add(.18, width), graph.sub(float(values["deck_length"]), y)))
    column = graph.abs(x)
    phase = graph.fract(graph.div(graph.add(graph.add(y, graph.mul(column, .64)), .18), 2.2))
    arrow = graph.mul(graph.sub(1.0, graph.smooth(.045, graph.add(.045, graph.mul(width, .70)), graph.minimum(phase, graph.sub(1.0, phase)))), graph.sub(1.0, graph.smooth(.91, .96, column)))
    color_scale = graph.sub(graph.sub(graph.add(.98, graph.mul(graph.add(graph.mul(grain, .17), graph.mul(grit, .12)), near_grain)), graph.mul(rubber, .22)), graph.mul(joint, .18))
    deck = graph.scale_color(linear_color(values["deck_tint"]), color_scale)
    marking = graph.mul(graph.maximum(graph.maximum(graph.mul(edge, .88), last), graph.mul(arrow, .67)), graph.add(.86, graph.mul(graph.mul(grain, near_grain), .17)))
    deck = graph.mix_color(deck, linear_color(values["paint_tint"]), marking)
    on_deck = graph.step(0.0, y)
    graph.put(pbr.inputs["Base Color"], graph.rgb(graph.mix_color(linear_color(values["side_tint"]), deck, on_deck)))
    rough = graph.clamp(graph.add(graph.sub(.85, graph.mul(rubber, .18)), graph.mul(graph.mul(grain, near_grain), .14)), .5, .96)
    graph.put(pbr.inputs["Roughness"], graph.mix(.73, rough, on_deck))
    graph.put(pbr.inputs["Metallic"], graph.mix(.15, 0.0, on_deck))
    pbr.inputs["Specular IOR Level"].default_value = .3


def decal(graph, values, time):
    pbr = graph.principled()
    original = graph.components(graph.value(pbr.inputs["Base Color"]))
    x, y = graph.godot_uv()
    wet_value, _ = graph.godot_uv(1)
    wet = graph.step(.5, wet_value)
    geometry = graph.node("ShaderNodeNewGeometry")
    dot = graph.node("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    graph.put(dot.inputs[0], geometry.outputs["Normal"])
    graph.put(dot.inputs[1], geometry.outputs["Incoming"])
    facing = graph.clamp(dot.outputs["Value"])
    fresnel = graph.op("POWER", graph.sub(1.0, facing), 3.0)
    mirror = graph.mix_color(linear_color(values["sky_tint"]), linear_color(values["horizon_tint"]), fresnel)
    ripple = graph.add(.5, graph.mul(.5, graph.mul(graph.sin(graph.add(graph.mul(x, 160.0), time * 1.3)), graph.sin(graph.sub(graph.mul(y, 150.0), time * 1.1)))))
    wet_albedo = graph.mix_color(original, graph.scale_color(mirror, .35), .6)
    graph.put(pbr.inputs["Base Color"], graph.rgb(graph.mix_color(original, wet_albedo, wet)))
    graph.put(pbr.inputs["Roughness"], graph.mix(.86, .04, wet))
    graph.put(pbr.inputs["Specular IOR Level"], graph.mix(.3, .9, wet))
    # EMISSION in the source shader uses tex.a, not tex.a * COLOR.a. The
    # latter remains connected to the imported material's transparency only.
    atlas_nodes = [n for n in graph.nodes if n.type == "TEX_IMAGE"]
    if len(atlas_nodes) != 1 or atlas_nodes[0].image is None:
        raise ValueError("Exactly one actual imported detail atlas is required")
    alpha = atlas_nodes[0].outputs["Alpha"]
    emission_scale = graph.mul(graph.mul(graph.add(.18, graph.mul(.55, fresnel)), graph.add(.9, graph.mul(.1, ripple))), graph.mul(alpha, wet))
    graph.put(pbr.inputs["Emission Color"], graph.rgb(graph.scale_color(mirror, emission_scale)))
    pbr.inputs["Emission Strength"].default_value = 1.0


def flow(graph, values, time):
    pbr = graph.principled()
    if values["motes"]:
        graph.put(pbr.inputs["Emission Color"], graph.value(pbr.inputs["Base Color"]))
        pbr.inputs["Emission Strength"].default_value = .8
        return
    x, y = graph.godot_uv()
    run = graph.sub(graph.mul(y, 18.0), time * 1.5 * values["motion_gain"])
    ribbon = graph.add(.5, graph.mul(.5, graph.sin(graph.add(run, graph.mul(graph.sin(graph.mul(x, 31.0)), .5)))))
    strands = graph.add(.5, graph.mul(.5, graph.sin(graph.add(graph.mul(x, 71.0), graph.mul(run, .15)))))
    color = linear_color(values["flow_color"])
    graph.put(pbr.inputs["Base Color"], graph.rgb(graph.scale_color(color, graph.add(graph.add(.55, graph.mul(ribbon, .3)), graph.mul(strands, .15)))))
    graph.put(pbr.inputs["Emission Color"], graph.rgb(graph.scale_color(color, graph.add(.2, graph.mul(ribbon, .22)))))
    pbr.inputs["Emission Strength"].default_value = 1.0


def apply_transfers(bpy, receipt, camera, height):
    results = []
    for row in receipt["materials"]:
        if row["class"] != "ShaderMaterial":
            continue
        kind = PurePosixPath(row["shader"]).name
        expected = REVIEWED_SHADERS.get(kind)
        if expected is None or row["shader_sha256"] != expected:
            raise ValueError(f"Unreviewed shader source: {kind}")
        name = row["exported_name"]
        material = bpy.data.materials.get(name)
        if material is None:
            raise ValueError(f"Missing actual transferred material: {name}")
        graph = Graph(material)
        values = row["uniforms"]
        note = "source texture, attributes and CPU-baked original vertex stage"
        if kind == "kart_windwerk_deck.gdshader": windwerk(graph)
        elif kind == "kart_ramp_surface.gdshader":
            ramp(graph, values, camera, height)
            note = "original procedural equations; camera-footprint approximation of fwidth"
        elif kind == "kart_detail_decal.gdshader": decal(graph, values, receipt["shader_time"])
        elif kind == "kart_spectacle_flow.gdshader": flow(graph, values, receipt["shader_time"])
        elif kind == "kart_detail_glow.gdshader":
            emissions = [n for n in graph.nodes if n.type == "EMISSION"]
            if len(emissions) != 1:
                raise ValueError(f"Original unlit color graph missing: {name}")
            emissions[0].inputs["Strength"].default_value = float(values["energy"])
        elif kind == "kart_meshy_paint.gdshader":
            if not values.get("cpu_texture_transfer", {}).get("original_image_data_sha256"):
                raise ValueError("Original vehicle texture was not bound")
        elif kind == "kart_tyre_sparks.gdshader":
            note = "original ballistic vertex positions, tint and alpha; glTF transparent emission, not native additive raster blending"
        results.append({"name": name, "shader": kind, "source_sha256": expected,
                        "transfer": note, "native_raster_equivalent": False})
    return results
