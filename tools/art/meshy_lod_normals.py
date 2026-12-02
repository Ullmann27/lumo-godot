"""Final geometry normals with shared, connected, bounded-angle fans.

This routine uses no original normal attribute. A fan only crosses a geometric
edge incident to exactly two faces, and never a right or obtuse hard edge.
Every face in a shared fan must remain within 45 degrees of its common normal.
"""
from __future__ import annotations
from collections import defaultdict
from itertools import combinations
import math
import numpy as np

def geometry_normals(positions,uvs,indices,max_degrees=45.0):
    tri=np.asarray(indices,dtype=np.uint32).reshape(-1,3)
    positions=np.asarray(positions,dtype=np.float32)
    uvs=np.asarray(uvs,dtype=np.float32)
    corners=positions[tri].astype(np.float64)
    cross=np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    lengths=np.linalg.norm(cross,axis=1)
    if not np.isfinite(lengths).all() or np.any(lengths<=0):
        raise ValueError("Final geometry has zero-area or nonfinite triangles")
    face_normals=cross/lengths[:,None]
    canonical={};vertex_positions=[]
    for point in positions:
        vertex_positions.append(canonical.setdefault(tuple(float(v) for v in point),len(canonical)))
    geom=np.asarray(vertex_positions,dtype=np.int64)[tri]
    edges=defaultdict(list);angles={};incident=defaultdict(set)
    for face in range(len(tri)):
        for corner in range(3):
            vertex=int(geom[face,corner])
            other=int(geom[face,(corner+1)%3])
            edges[(min(vertex,other),max(vertex,other))].append(face)
            incident[vertex].add(face)
            a=corners[face,(corner+1)%3]-corners[face,corner]
            b=corners[face,(corner+2)%3]-corners[face,corner]
            angles[(face,vertex)]=math.atan2(float(np.linalg.norm(np.cross(a,b))),float(np.dot(a,b)))
    threshold=math.cos(math.radians(max_degrees))
    neighbors=defaultdict(set)
    for edge,faces in edges.items():
        if len(faces)!=2 or faces[0]==faces[1]:
            continue
        a,b=faces
        # Adjacent faces less than 90 degrees apart can share a normal that is
        # within 45 degrees of both. A 45 degree adjacency cutoff needlessly
        # splits such feasible fans; normal_of still enforces the final cone.
        # Keep right/obtuse edges hard, independently of fan subdivision.
        if float(np.dot(face_normals[a],face_normals[b]))<=0.0:
            continue
        for vertex in edge:
            neighbors[(a,vertex)].add(b)
            neighbors[(b,vertex)].add(a)
    assigned={}
    corner_uv={}
    for face in range(len(tri)):
        for corner in range(3):
            corner_uv[(face,int(geom[face,corner]))]=uvs[int(tri[face,corner])].tobytes()
    shared_fans=0
    subdivided_components=0
    feasible_cone_fallbacks=0
    normal_cache={}
    def normal_of(faces,vertex):
        nonlocal feasible_cone_fallbacks
        key=(vertex,tuple(sorted(faces)))
        if key in normal_cache:
            return normal_cache[key]
        total=np.zeros(3,dtype=np.float64)
        for face in sorted(faces):
            total+=face_normals[face]*angles[(face,vertex)]
        length=float(np.linalg.norm(total))
        if not math.isfinite(length) or length<=0:
            normal_cache[key]=None
            return None
        normal=total/length
        values=face_normals[list(key[1])]
        if np.min(values@normal)<threshold-1e-12:
            # A biased angle-weighted average may fail even though a common
            # bounded normal exists. The smallest spherical cap in this
            # hemisphere is supported by one, two, or three input normals.
            # Enumerate those candidates and accept only an actual common cone.
            # Opposite pairs cannot fit in the unchanged 45-degree cap.
            if np.min(values@values.T)<math.cos(2*math.radians(max_degrees))-1e-12:
                normal_cache[key]=None
                return None
            candidates=[value for value in values]
            for a,b in combinations(values,2):
                candidate=a+b
                norm=float(np.linalg.norm(candidate))
                if norm>1e-15:candidates.append(candidate/norm)
            for a,b,c in combinations(values,3):
                candidate=np.cross(b-a,c-a)
                norm=float(np.linalg.norm(candidate))
                if norm>1e-15:
                    candidate/=norm
                    if float(np.dot(candidate,a))<0:candidate=-candidate
                    candidates.append(candidate)
            candidates=np.asarray(candidates,dtype=np.float64)
            scores=np.min(candidates@values.T,axis=1)
            best=int(np.argmax(scores))
            if scores[best]<threshold-1e-12:
                normal_cache[key]=None
                return None
            normal=candidates[best]
            feasible_cone_fallbacks+=1
        result=np.asarray(normal,dtype=np.float32)
        normal_cache[key]=result
        return result
    def bounded_partition(component,vertex):
        # Cutting nonmanifold and right/obtuse edges leaves paths or cycles in
        # the link of a vertex. Dynamic programming finds a deterministic
        # contiguous partition of each fan, minimizing actual POSITION+UV
        # corner groups rather than depending on greedy face numbering.
        adjacency={face:sorted(neighbors.get((face,vertex),set())&component) for face in component}
        if any(len(value)>2 for value in adjacency.values()):
            raise ValueError("Manifold normal fan has branching adjacency")
        endpoints=[face for face in sorted(component) if len(adjacency[face])<2]
        start=endpoints[0] if endpoints else min(component)
        ordered=[];previous=None;current=start
        while current not in ordered:
            ordered.append(current)
            following=[face for face in adjacency[current] if face!=previous]
            if not following:break
            previous,current=current,following[0]
        if set(ordered)!=component:
            raise ValueError("Normal fan ordering is incomplete")
        rotations=range(1) if endpoints else range(len(ordered))
        best=None
        for shift in rotations:
            sequence=ordered[shift:]+ordered[:shift]
            # (vertex cost, group count, deterministic group keys, groups)
            dp=[(0,0,(),[])]
            for end in range(1,len(sequence)+1):
                choices=[]
                for begin in range(end):
                    faces=tuple(sequence[begin:end])
                    normal=normal_of(faces,vertex)
                    if normal is None:continue
                    prefix=dp[begin]
                    cost=len({corner_uv[(face,vertex)] for face in faces})
                    keys=prefix[2]+(tuple(sorted(faces)),)
                    choices.append((prefix[0]+cost,prefix[1]+1,keys,
                                    prefix[3]+[(set(faces),normal)]))
                if not choices:raise ValueError("No valid bounded normal partition")
                dp.append(min(choices,key=lambda item:item[:3]))
            if best is None or dp[-1][:3]<best[:3]:best=dp[-1]
        return best[3]
    for vertex in sorted(incident):
        unseen=set(incident[vertex])
        components=[]
        while unseen:
            start=min(unseen)
            component={start};queue=[start];unseen.remove(start)
            while queue:
                face=queue.pop()
                for other in sorted(neighbors.get((face,vertex),())):
                    if other in unseen:
                        unseen.remove(other);component.add(other);queue.append(other)
            components.append(component)
        for component in components:
            normal=normal_of(component,vertex)
            if normal is not None:
                groups=[(component,normal)]
            else:
                subdivided_components+=1
                groups=bounded_partition(component,vertex)
            for group,normal in groups:
                shared_fans+=1
                for face in group:
                    if (face,vertex) in assigned:
                        raise ValueError("Normal fan assignment overlaps")
                    assigned[(face,vertex)]=normal
    output_positions=[];output_uvs=[];output_normals=[];output_indices=[]
    vertex_keys={}
    minimum_dot=1.0
    for face in range(len(tri)):
        for corner in range(3):
            original=int(tri[face,corner])
            vertex=int(geom[face,corner])
            normal=assigned[(face,vertex)]
            dot=float(np.dot(face_normals[face],normal))
            if not math.isfinite(dot) or dot<threshold-1e-6:
                raise ValueError("Final shared normal violates the face cone")
            minimum_dot=min(minimum_dot,dot)
            # Input-normal splits must not survive merely because their old
            # attribute indices differ: use the actual unchanged POSITION+UV.
            key=(tuple(float(v) for v in positions[original]),
                 tuple(float(v) for v in uvs[original]),normal.tobytes())
            target=vertex_keys.get(key)
            if target is None:
                target=len(output_positions);vertex_keys[key]=target
                output_positions.append(positions[original]);output_uvs.append(uvs[original]);output_normals.append(normal)
            output_indices.append(target)
    return (np.asarray(output_positions,dtype=np.float32),np.asarray(output_normals,dtype=np.float32),
        np.asarray(output_uvs,dtype=np.float32),np.asarray(output_indices,dtype=np.uint32),
        {"method":"shared_disjoint_connected_bounded_final_geometry_fans",
         "hard_edge_angle_degrees":90.0,"hard_edge_angle_is_exclusive":True,
         "maximum_face_fan_angle_degrees":max_degrees,
         "minimum_face_corner_normal_dot":minimum_dot,"opposed_final_corners":0,
         "shared_geometric_fans":shared_fans,"components_requiring_bounded_subdivision":subdivided_components,
         "feasible_spherical_cap_fallbacks":feasible_cone_fallbacks,
         "partition":"deterministic_minimum_uv_vertex_cost_connected_path_or_cycle"})
