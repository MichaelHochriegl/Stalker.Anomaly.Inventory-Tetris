"""Test contact across UV seams and seat small fittings after mesh reduction."""
from mathutils import Vector
from mathutils.bvhtree import BVHTree


def islands(points, faces):
    # A vertex on an atlas seam has several records in the exported OGF.
    groups = {}
    for face in faces:
        keys = [tuple(points[i]) for i in face]
        adjacent = [groups[k] for k in keys if k in groups]
        big = max(adjacent, key=len, default=set())
        for part in adjacent:
            if part is not big:
                big.update(part)
                for k in part:
                    groups[k] = big
        big.update(keys)
        for k in keys:
            groups[k] = big
    pieces = {}
    for face in faces:
        pieces.setdefault(id(groups[tuple(points[face[0]])]), []).append(face)
    return sorted(pieces.values(), key=len, reverse=True)


def tree(points, faces):
    return BVHTree.FromPolygons(points, faces, all_triangles=True)


def connected(points, faces):
    """Combine intersecting parts so the fittings move as rigid assemblies."""
    groups = []
    for part in islands(points, faces):
        bvh = tree(points, part)
        merged = list(part)
        rest = []
        for existing, mesh in groups:
            if bvh.overlap(mesh):
                merged.extend(existing)
            else:
                rest.append((existing, mesh))
        rest.append((merged, tree(points, merged) if len(merged) > len(part) else bvh))
        groups = rest
    return sorted((part for part, _ in groups), key=len, reverse=True)


def seat(data):
    # Scene dimensions in cm. Only correct residual gaps below 8 mm.
    # A larger separation needs a change to the original construction.
    points = [v.co.copy() for v in data.vertices]
    faces = [tuple(t.vertices) for t in data.loop_triangles]
    body, *loose = connected(points, faces)
    if not loose:
        return
    while loose:
        target = tree(points, body)
        best = None
        for part in loose:
            samples = [points[i] for i in sorted({i for face in part for i in face})]
            samples.extend((points[a]+points[b]+points[c])/3 for a,b,c in part)
            for p in samples:
                q, normal, _, distance = target.find_nearest(p)
                if best is None or distance < best[0]:
                    best = distance, q-p, normal, part
        distance, delta, normal, part = best
        if distance > .8:
            raise ValueError(f"{data.name} has an unmounted part at {distance*10:.2f} mm")
        ids = {i for face in part for i in face}
        for depth in (.035, .012, .002):
            for i in ids:
                points[i] = data.vertices[i].co + delta - normal*depth
            if target.overlap(tree(points, part)):
                break
        else:
            raise ValueError(f"{data.name} fitting missed the backing surface")
        for i in ids:
            data.vertices[i].co = points[i]
        loose.remove(part)
        body.extend(part)
        print(f"Seated {len(part)} triangles across {distance*10:.2f} mm", flush=True)


if __name__ == "__main__":
    import os
    from pathlib import Path
    import struct
    import sys
    sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
    from package import WORLD_ASSETS, ogf_chunks
    stage = Path(sys.argv[sys.argv.index("--")+1])
    errors = []
    for key in WORLD_ASSETS:
        root = ogf_chunks((stage/(key+".ogf")).read_bytes())
        child = ogf_chunks(ogf_chunks(root[9])[0])
        points = [Vector(row[:3]) for row in struct.iter_unpack("<14fI",child[3][8:])]
        faces = list(struct.iter_unpack("<3H",child[4][4:]))
        groups = connected(points, faces)
        if len(groups) != 1:
            errors.append((key, len(groups)-1))
    if errors:
        print(f"Unconnected assemblies {errors}", file=sys.stderr, flush=True)
        os._exit(1)
    print(f"Verified physical contact in {len(WORLD_ASSETS)} exported models", flush=True)
    os._exit(0)
