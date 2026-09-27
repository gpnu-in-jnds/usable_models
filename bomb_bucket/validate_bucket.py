"""Audit STL topology and actual bucket cross-sections using Python stdlib.

Run from any directory: python models/bomb_bucket/validate_bucket.py
Reuses the repository's existing, read-only target mesh auditor.
"""

import hashlib
import json
from pathlib import Path
import runpy
import struct


ROOT = Path(__file__).resolve().parent


def intersections(triangles, axis, origin):
    """Intersect an axis-parallel line with every triangle; merge edge hits."""
    plane = [i for i in range(3) if i != axis]
    result = []
    for a, b, c in triangles:
        ux, uy = [b[k] - a[k] for k in plane]
        vx, vy = [c[k] - a[k] for k in plane]
        px, py = [origin[k] - a[k] for k in plane]
        det = ux * vy - uy * vx
        if abs(det) < 1e-12:
            continue
        u = (px * vy - py * vx) / det
        v = (ux * py - uy * px) / det
        if u >= -1e-8 and v >= -1e-8 and u + v <= 1 + 1e-8:
            result.append(a[axis] + u * (b[axis] - a[axis])
                          + v * (c[axis] - a[axis]))
    distinct = []
    for value in sorted(result):
        if not distinct or abs(distinct[-1] - value) > 1e-5:
            distinct.append(value)
    return distinct


def main():
    path = ROOT / "bomb_bucket.stl"
    auditor = runpy.run_path(str(ROOT.parent / "target" / "export_target.py"))
    topology = auditor["audit"](path)
    data = path.read_bytes()
    triangles = []
    for offset in range(84, len(data), 50):
        values = struct.unpack_from("<12fH", data, offset)
        triangles.append([values[3:6], values[6:9], values[9:12]])

    # Expected values independently express the user's default dimensions,
    # rather than reading derived values back from the implementation.
    samples = [
        ("flat_closed_base", 0, (0, 0, 1.5), [-30, 30]),
        ("body_and_vertical_bore", 0, (0, 0, 25), [-30, -27, 27, 30]),
        ("support_bevel_start", 0, (0, 0, 44.5), [-30, -27, 27, 30]),
        ("45_degree_external_support", 0, (0, 0, 45.5), [-31, -27, 27, 31]),
        ("rim_diameter_and_opening", 0, (0, 0, 48), [-33, -27, 27, 33]),
        ("top_edge_chamfer", 0, (0, 0, 49.6), [-32.6, -27, 27, 32.6]),
        ("centre_has_floor_but_no_roof", 2, (0.137, 0.219, 0), [0, 3]),
        ("near_wall_has_floor_but_no_roof", 2, (26.8, 0.019, 0), [0, 3]),
        ("wall_reaches_total_height", 2, (28, 0.017, 0), [0, 50]),
    ]
    checks = []
    for name, axis, origin, expected in samples:
        actual = intersections(triangles, axis, origin)
        passed = (len(actual) == len(expected)
                  and all(abs(a - b) < 0.001 for a, b in zip(actual, expected)))
        checks.append({"name": name, "axis": "xyz"[axis],
                       "origin_mm": origin, "expected_mm": expected,
                       "actual_mm": actual, "passed": passed})
        if not passed:
            raise AssertionError(f"{name}: expected {expected}; found {actual}")
    if topology["size_mm"] != [66.0, 66.0, 50.0]:
        raise AssertionError("Unexpected bounding box")

    report = {
        "units": "mm",
        "source_sha256": hashlib.sha256((ROOT / "bomb_bucket.scad").read_bytes()).hexdigest(),
        "topology": topology,
        "section_checks": checks,
        "nominal_object_diameter_mm": 40,
        "nominal_radial_clearance_mm": (54 - 40) / 2,
        "mouth_to_floor_depth_mm": 50 - 3,
        "below_rim_depth_mm": 50 - 2.5 - 3,
        "print_direction": "Flat bottom down; Z=0",
        "supports": "Designed without supports; flange underside is a 45 degree ramp",
        "limits": "Geometry checks only; not physically printed or drop-tested.",
    }
    log = ROOT / "export.log"
    if log.exists():
        report["openscad_export_log"] = log.read_text(encoding="utf-8")
    (ROOT / "validation.json").write_text(
        json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"PASS: all {len(checks)} cross-section checks; bounding box 66 x 66 x 50 mm.")


if __name__ == "__main__":
    main()
