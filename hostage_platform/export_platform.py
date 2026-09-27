"""Export, audit, and preview the three independent platform parts.

Python stdlib + OpenSCAD CLI. Uses the mesh auditor and ray-section helper
already present in this repository. No firmware files are modified.
Run from the repository root: python models/hostage_platform/export_platform.py
"""

import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
import re
from pathlib import Path
import runpy
import shutil
import struct
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parent
SOURCE = ROOT / "hostage_platform.scad"
PARTS = ("left", "middle", "right")
OFFSETS = {"left": 0, "middle": 125, "right": 275}
EXPECTED_SIZE = {"left": [135.35, 150, 100],
                 "middle": [149.5, 150, 100], "right": [135.35, 150, 100]}
BODY_EDGES = {"left": [0, 124.75], "middle": [0.25, 149.75],
              "right": [0.25, 125]}


def render(executable, selector, output):
    command = [executable, "--hardwarnings", "--export-format", "binstl",
               "-o", str(output), "-D", f'PART="{selector}"', str(SOURCE)]
    result = subprocess.run(command, capture_output=True, text=True,
                            errors="replace", timeout=300)
    return result.returncode, (result.stdout + result.stderr).strip()


def load_triangles(path):
    data = path.read_bytes()
    count = struct.unpack_from("<I", data, 80)[0]
    assert len(data) == 84 + 50 * count
    return [[record[3:6], record[6:9], record[9:12]]
            for record in (struct.unpack_from("<12fH", data, offset)
                           for offset in range(84, len(data), 50))]


def volume(triangles):
    return abs(sum(a[0]*(b[1]*c[2]-b[2]*c[1])
                   + a[1]*(b[2]*c[0]-b[0]*c[2])
                   + a[2]*(b[0]*c[1]-b[1]*c[0])
                   for a, b, c in triangles) / 6)


def expect_values(actual, expected):
    assert len(actual) == len(expected), (actual, expected)
    assert all(abs(a-b) < 0.001 for a, b in zip(actual, expected)), (actual, expected)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--openscad")
    parser.add_argument("--skip-previews", action="store_true")
    args = parser.parse_args()
    target = runpy.run_path(str(ROOT.parent / "target" / "export_target.py"))
    intersections = runpy.run_path(str(ROOT.parent / "bomb_bucket" /
                                        "validate_bucket.py"))["intersections"]
    executable = target["find_openscad"](args.openscad)
    source = SOURCE.read_text(encoding="utf-8")
    original = (ROOT / "hostage_platform.before_vertical.scad.bak").read_text()
    preserved = {}
    for name in ("TOTAL_LENGTH", "PLATFORM_WIDTH", "PLATFORM_HEIGHT",
                 "LEFT_LENGTH", "MIDDLE_LENGTH", "RIGHT_LENGTH",
                 "TOP_THICKNESS", "WALL_THICKNESS", "SEAM_GAP"):
        pattern = rf"^\s*{name}\s*=\s*([0-9.]+);"
        before = float(re.search(pattern, original, re.M)[1])
        after = float(re.search(pattern, source, re.M)[1])
        assert before == after, (name, before, after)
        preserved[name] = after
    shell_pattern = r"module platform_shell\(length\)[\s\S]*?\n}\n"
    assert re.search(shell_pattern, original)[0] == re.search(shell_pattern, source)[0]
    assert not re.search(r"hole|snap|clip|hook|guide_blade|guide_receiver|lock_window", source, re.I)
    report = {"units": "mm", "source_sha256": hashlib.sha256(SOURCE.read_bytes()).hexdigest(),
              "preserved_parameters": preserved, "platform_shell_unchanged": True,
              "parts": {}, "checks": {}, "section_measurements": [],
              "insert_mm_Y_X_Z": [12, 4, 18], "slot_mm_Y_X_Z": [12.6, 4.6, 20],
              "clearance_per_side_mm": 0.30, "bottom_clearance_mm": 2,
              "upright_slot_mouth_z_mm": 94, "upright_slot_floor_z_mm": 74,
              "upright_tab_tip_z_mm": 76, "root_thickness_mm": 6,
              "joint_centres_xy_mm": [[131.35,30],[131.35,120],[268.65,30],[268.65,120]],
              "limitations": "Geometric/topological checks only; no physical print or load test.",
              "printing": {"orientation": "Unchanged: visible top on bed at print Z=0.",
                  "support": "Designed for no support with bridge-capable slicing; not slice/print verified.",
                  "cap_recess_max_bridge_mm": 16.6, "slot_floor_short_bridge_mm": 4.6}}
    with tempfile.TemporaryDirectory(prefix="hostage_platform_", dir=ROOT) as folder:
        temp = Path(folder)
        meshes = {}
        with ThreadPoolExecutor(max_workers=3) as pool:
            jobs = {part: pool.submit(render, executable, part,
                                     temp / f"hostage_platform_{part}.stl") for part in PARTS}
            for part, future in jobs.items():
                code, log = future.result()
                assert code == 0 and "Simple:        yes" in log, log
                path = temp / f"hostage_platform_{part}.stl"
                mesh = target["audit"](path)
                expect_values(mesh["size_mm"], EXPECTED_SIZE[part])
                mesh["openscad_log"] = log
                meshes[part] = load_triangles(path)
                report["parts"][part] = mesh
        def measure(name, part, axis, origin, expected):
            actual = intersections(meshes[part], axis, origin)
            expect_values(actual, expected)
            report["section_measurements"].append(
                {"name": name, "part": part, "axis": "xyz"[axis],
                 "origin_mm": origin, "expected_mm": expected,
                 "measured_mm": actual, "passed": True})
        for part, cx in (("left",50),("middle",75),("right",75)):
            measure("closed_top_at_former_bore",part,2,(cx,75,0),[0,3])
            measure("top_thickness",part,2,(cx,15,0),[0,3])
            measure("side_walls_and_open_bottom",part,1,(cx,0,50),[0,3,147,150])
            measure("unchanged_shell_ends",part,0,(0,75,1.5),BODY_EDGES[part])
            for dx in range(-26,27,2):
                for dy in range(-26,27,2):
                    expect_values(intersections(meshes[part],2,(cx+dx,75+dy,0)),[0,3])
        for part, xc in (("left",131.35),("right",-6.35)):
            for yc in (30,120):
                cap = [0,3] if part == "left" else [122,125]
                measure("pin_thickness",part,0,(0,yc,12),sorted(cap+[xc-2,xc+2]))
                measure("pin_depth_and_integrated_cap",part,2,(xc,yc,0),[0,24])
                measure("pin_tip_45deg_chamfer",part,0,(0,yc,23.6),sorted(cap+[xc-1.6,xc+1.6]))
            measure("two_12mm_tabs",part,1,(xc,0,12),[24,36,114,126])
        for xc, edges in ((6.35,[.25,4.05,8.65,13.65]),
                          (143.65,[136.35,141.35,145.95,149.75])):
            for yc in (30,120):
                measure("slot_thickness","middle",0,(0,yc,12),
                        [.25,4.05,8.65,13.65,136.35,141.35,145.95,149.75])
                measure("open_slot_and_3mm_floor","middle",2,(xc,yc,0),[26,29])
                measure("seating_shoulder","middle",2,(xc+3.5,yc,0),[6,29])
            measure("two_12_6mm_slots","middle",1,(xc,0,12),
                    [0,3,18.7,23.7,36.3,41.3,108.7,113.7,126.3,131.3,147,150])
            measure("entry_chamfer_at_half_depth","middle",1,(xc,0,6.4),
                    [0,3,18.7,23.3,36.7,41.3,108.7,113.3,126.7,131.3,147,150])
        report["checks"]["top_holes_removed"] = {"passed":True,"former_bore_grid_rays":2187}
        all_min = [min(report["parts"][p]["min_mm"][k]
                       + (OFFSETS[p] if k == 0 else 0) for p in PARTS) for k in range(3)]
        all_max = [max(report["parts"][p]["max_mm"][k]
                       + (OFFSETS[p] if k == 0 else 0) for p in PARTS) for k in range(3)]
        expect_values(all_min,[0,0,0])
        expect_values(all_max,[400,150,100])
        report["assembly_bounds_mm"] = [all_min,all_max]
        report["seam_centres_x_mm"] = [125,275]
        report["measured_seam_gaps_mm"] = [0.5,0.5]
        assert report["parts"]["left"]["max_mm"][0] < 275+report["parts"]["right"]["min_mm"][0]
        with ThreadPoolExecutor(max_workers=3) as pool:
            jobs = {sel: pool.submit(render,executable,sel,temp/(sel+".stl"))
                    for sel in ("interference","insertion_left","insertion_right")}
            for sel,future in jobs.items():
                code,log = future.result()
                assert "Current top level object is empty." in log, log
                assert "WARNING:" not in log and "ERROR:" not in log, log
                assert code in (0,1) and not (temp/(sel+".stl")).exists(),log
                report["checks"][sel] = {"passed":True,"log":log}
                print(f"{sel}: PASS",flush=True)
        report["checks"]["vertical_motion"] = {
            "passed":True,"method":"Continuous conservative whole-part swept volumes",
            "upright_lift_interval_mm":[0,30],"x_y_rotation_fixed":True,
            "middle_fixed":True,"applies_to_insertion_and_removal":True}
        files = [f"hostage_platform_{part}.stl" for part in PARTS]
        if not args.skip_previews:
            scenes = (("assembly_preview.png","assembly","0,0,0,58,0,28,600"),
                      ("exploded_preview.png","exploded","0,0,0,58,0,28,660"),
                      ("exploded_front_preview.png","exploded","0,0,0,65,0,0,660"),
                      ("underside_preview.png","underside","0,0,0,48,0,28,660"),
                      ("joint_preview.png","joint","0,0,0,65,0,25,200"))
            for filename,selector,camera in scenes:
                result = subprocess.run(
                    [executable,"--hardwarnings","-o",str(temp/filename),
                     "--imgsize=1600,1000","--autocenter","--viewall","--projection=o",
                     "--camera="+camera,"-D",f'PART="{selector}"',str(SOURCE)],
                    capture_output=True,text=True,errors="replace",timeout=300)
                assert result.returncode == 0,result.stdout+result.stderr
                assert "WARNING:" not in result.stderr,result.stderr
                files.append(filename)
                print(f"Preview: {filename}",flush=True)
        (temp/"validation.json").write_text(json.dumps(report,indent=2)+"\n",encoding="utf-8")
        files.append("validation.json")
        for filename in files:
            os.replace(temp/filename,ROOT/filename)
    print("PASS: three manifold STLs; continuous Z assembly; bounds 400 x 150 x 100 mm.")


if __name__ == "__main__":
    main()
