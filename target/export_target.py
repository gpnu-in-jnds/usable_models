"""Export the four printable parts and audit their STL topology (stdlib only).

Run: python models/target/export_target.py
     python models/target/export_target.py --validate-only
Artifacts and the inspectable JSON validation report stay beside target.scad.
"""

import argparse
from collections import defaultdict
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
import struct
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parent
PARTS = {"base": "target_base.stl", "inner": "target_inner.stl",
         "outer_ring": "target_outer_ring.stl", "box": "target_box.stl"}


def find_openscad(explicit):
    candidates = [explicit, shutil.which("openscad"),
                  r"C:\Program Files\OpenSCAD\openscad.exe",
                  r"C:\Program Files (x86)\OpenSCAD\openscad.exe"]
    for path in candidates:
        if path and Path(path).is_file():
            return str(path)
    raise SystemExit("OpenSCAD CLI not found; pass --openscad PATH")


def render(executable, part, destination):
    result = subprocess.run(
        [executable, "--hardwarnings", "--export-format", "binstl",
         "-o", str(destination), "-D", f'PART="{part}"',
         str(ROOT / "target.scad")],
        capture_output=True, text=True, errors="replace", timeout=300)
    log = (result.stdout + result.stderr).strip()
    if result.returncode or "WARNING:" in log or "ERROR:" in log:
        raise RuntimeError(f"{part}: OpenSCAD exit {result.returncode}\n{log}")
    print(f"Rendered {part}: {destination.name}", flush=True)
    return log


def empty_geometry_check(executable, part, destination):
    result = subprocess.run(
        [executable, "--hardwarnings", "--export-format", "binstl",
         "-o", str(destination), "-D", f'PART="{part}"',
         str(ROOT / "target.scad")],
        capture_output=True, text=True, errors="replace", timeout=300)
    log = (result.stdout + result.stderr).strip()
    # OpenSCAD 2021.01 returns 1 for an intentionally empty top-level object.
    passed = ("Current top level object is empty." in log
              and "WARNING:" not in log and "ERROR:" not in log
              and result.returncode in (0, 1)
              and not destination.exists())
    if not passed:
        raise RuntimeError(f"Unexpected geometry in {part}:\n{log}")
    print(f"Clearance check {part}: empty (PASS)", flush=True)
    return {"passed": passed, "log": log}


def render_previews(executable, directory):
    views = {
        "assembly_preview.png": ("preview", "230,-380,235,0,0,85", "1400,1200"),
        "front_preview.png": ("front", "0,-400,83,0,0,83", "1200,1400"),
        "exploded_preview.png": ("exploded", "250,-500,280,0,0,180", "1000,1600"),
        "face_connections_preview.png": ("face_connections", "170,-220,270,0,-10,5", "1500,1200"),
    }
    for filename, (part, camera, size) in views.items():
        result = subprocess.run(
            [executable, "--hardwarnings", "--preview", "--projection", "o",
             "--colorscheme", "Tomorrow", "--viewall", "--autocenter",
             "--imgsize", size, "--camera", camera,
             "-D", f'PART="{part}"', "-o", str(directory / filename),
             str(ROOT / "target.scad")],
            capture_output=True, text=True, errors="replace", timeout=300)
        log = result.stdout + result.stderr
        if result.returncode or "WARNING:" in log or "ERROR:" in log:
            raise RuntimeError(f"Preview failed for {part}:\n{log}")
        print(f"Rendered preview: {filename}", flush=True)
    return list(views)


def design_dimensions(executable, directory):
    destination = directory / "dimensions.echo"
    result = subprocess.run(
        [executable, "--hardwarnings", "-D", 'PART="dimensions"',
         "-o", str(destination), str(ROOT / "target.scad")],
        capture_output=True, text=True, errors="replace", timeout=30)
    log = result.stdout + result.stderr
    if destination.exists():
        log += destination.read_text(encoding="utf-8")
    match = re.search(r'ECHO: "DESIGN", (\[.*\])', log)
    if result.returncode or "WARNING:" in log or "ERROR:" in log or not match:
        raise RuntimeError(f"Cannot evaluate design dimensions:\n{log}")
    design = dict(json.loads(match.group(1)))
    if design["center_height_mm"] != 115:
        raise RuntimeError("Target centre must be 115 mm above box bottom")
    return design


def audit(path):
    data = path.read_bytes()
    if len(data) < 84:
        raise ValueError(f"Truncated STL: {path}")
    count = struct.unpack_from("<I", data, 80)[0]
    if len(data) != 84 + count * 50:
        raise ValueError(f"Not a valid binary STL: {path}")
    vertices, triangles, vertex_ids = [], [], {}
    for offset in range(84, len(data), 50):
        values = struct.unpack_from("<12fH", data, offset)
        triangle = []
        for start in (3, 6, 9):
            vertex = tuple(values[start:start + 3])
            if not all(math.isfinite(x) for x in vertex):
                raise ValueError("Nonfinite vertex")
            if vertex not in vertex_ids:
                vertex_ids[vertex] = len(vertices)
                vertices.append(vertex)
            triangle.append(vertex_ids[vertex])
        triangles.append(tuple(triangle))

    edges = defaultdict(list)
    incident = defaultdict(list)
    parent = list(range(count))

    def find(i):
        while i != parent[i]:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    degenerate = 0
    signed_volume = 0.0
    triangle_keys = set()
    duplicates = 0
    for index, tri in enumerate(triangles):
        key = tuple(sorted(tri))
        duplicates += key in triangle_keys
        triangle_keys.add(key)
        a, b, c = (vertices[i] for i in tri)
        ab = [b[k] - a[k] for k in range(3)]
        ac = [c[k] - a[k] for k in range(3)]
        cross = (ab[1]*ac[2] - ab[2]*ac[1],
                 ab[2]*ac[0] - ab[0]*ac[2],
                 ab[0]*ac[1] - ab[1]*ac[0])
        degenerate += sum(x*x for x in cross) < 1e-18
        signed_volume += (a[0]*(b[1]*c[2]-b[2]*c[1])
                          + a[1]*(b[2]*c[0]-b[0]*c[2])
                          + a[2]*(b[0]*c[1]-b[1]*c[0])) / 6
        for u, v in zip(tri, tri[1:] + tri[:1]):
            edges[tuple(sorted((u, v)))].append((index, u < v))
        for v in tri:
            incident[v].append(index)

    boundary = sum(len(owners) == 1 for owners in edges.values())
    nonmanifold = sum(len(owners) != 2 for owners in edges.values())
    bad_winding = 0
    for owners in edges.values():
        if len(owners) == 2:
            bad_winding += owners[0][1] == owners[1][1]
        for owner in owners[1:]:
            first, second = find(owners[0][0]), find(owner[0])
            parent[second] = first
    components = len({find(i) for i in range(count)})

    # A vertex of a closed manifold has one cyclic link. Edge incidence
    # alone would miss surfaces touching at a single nonmanifold vertex.
    bad_vertices = 0
    for vertex, faces in incident.items():
        graph = defaultdict(set)
        for face in faces:
            other = [i for i in triangles[face] if i != vertex]
            if len(other) != 2:
                bad_vertices += 1
                break
            graph[other[0]].add(other[1])
            graph[other[1]].add(other[0])
        else:
            todo = [next(iter(graph))]
            visited = set()
            while todo:
                item = todo.pop()
                if item not in visited:
                    visited.add(item)
                    todo.extend(graph[item] - visited)
            if len(visited) != len(graph) or any(len(g) != 2 for g in graph.values()):
                bad_vertices += 1

    lower = [min(v[k] for v in vertices) for k in range(3)]
    upper = [max(v[k] for v in vertices) for k in range(3)]
    passed = (components == 1 and not any((boundary, nonmanifold, bad_winding,
              bad_vertices, duplicates, degenerate)) and signed_volume > 0
              and abs(lower[2]) < 1e-6)
    result = {
        "file": path.name, "sha256": hashlib.sha256(data).hexdigest(),
        "passed": passed, "triangle_count": count,
        "size_mm": [round(upper[k] - lower[k], 6) for k in range(3)],
        "min_mm": lower, "max_mm": upper, "components": components,
        "boundary_edges": boundary, "nonmanifold_edges": nonmanifold,
        "nonmanifold_vertices": bad_vertices, "inconsistent_winding_edges": bad_winding,
        "degenerate_triangles": degenerate, "duplicate_triangles": duplicates,
        "signed_volume_mm3": round(signed_volume, 6),
    }
    print(json.dumps(result, ensure_ascii=False), flush=True)
    if not passed:
        raise RuntimeError(f"Mesh validation failed: {path.name}")
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openscad")
    parser.add_argument("--validate-only", action="store_true")
    parser.add_argument("--previews", action="store_true",
                        help="Also regenerate assembly, front, exploded and connection PNGs")
    args = parser.parse_args()
    executable = find_openscad(args.openscad)
    report = {"units": "mm", "source_sha256": hashlib.sha256(
        (ROOT / "target.scad").read_bytes()).hexdigest(), "parts": [],
        "limits": "Geometry/topology, continuous conservative face insertion envelopes and sampled box clearances only; no physical fit, fatigue or load test."}
    with tempfile.TemporaryDirectory(prefix="target_export_") as work:
        temp = Path(work)
        report["design"] = design_dimensions(executable, temp)
        for part, name in PARTS.items():
            if args.validate_only:
                report["parts"].append(audit(ROOT / name))
            else:
                log = render(executable, part, temp / name)
                mesh = audit(temp / name)
                mesh["openscad_log"] = log
                report["parts"].append(mesh)
        report["clearance_checks"] = {
            name: empty_geometry_check(executable, name, temp / (name + ".stl"))
            for name in ("interference", "insertion", "face_insertion", "outer_removal", "visual_obstruction")}
        previews = render_previews(executable, temp) if args.previews else []
        # Publish only after every part and assembly check succeeds.
        if not args.validate_only:
            for name in PARTS.values():
                shutil.copyfile(temp / name, ROOT / name)
        for name in previews:
            shutil.copyfile(temp / name, ROOT / name)
    (ROOT / "validation.json").write_text(
        json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print("All four parts and clearance checks passed.", flush=True)


if __name__ == "__main__":
    main()
