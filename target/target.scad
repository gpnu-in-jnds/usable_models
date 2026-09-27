/* 1:1 fixed visual / laser target. All dimensions are in mm.
 * PART: preview, base, inner, outer_ring, box, exploded, front, section,
 *       interference, insertion, face_insertion, outer_removal,
 *       visual_obstruction, face_connections, dimensions.
 * PART exports are oriented for printing, at Z=0.
 * OpenSCAD colors are preview only. Import STL as millimetres.
 *
 * Original faces remain 2 mm thick, at local assembled front Z=15.25.
 * Full assembly: Z up, front toward negative Y, target centre Z=115.
 * INNER_DIAMETER is the exact white-disc diameter. The ring bore includes
 * 2*FIT_CLEARANCE (55.5 mm default) so the faces can separate freely.
 */

// --------------------- Primary parameters -----------------------------
TARGET_DIAMETER = 100;
INNER_DIAMETER = 55;
MID_DIAMETER = 30;
CENTER_DIAMETER = 15;

BASE_THICKNESS = 3;
INNER_THICKNESS = 2;
OUTER_THICKNESS = 2;

FIT_CLEARANCE = 0.25;

GROOVE_WIDTH = 0.5;
GROOVE_DEPTH = 0.3;

// -------------------- Secondary parameters ----------------------------
REST_COUNT = 3;
REST_START_ANGLE = 90;
OUTER_REST_RADIUS = 45;
INNER_REST_RADIUS = 21;
FACE_TAB_RADIAL_WIDTH = 3;
FACE_TAB_TANGENTIAL_WIDTH = 6;
FACE_TAB_LENGTH = 4;
FACE_TAB_CHAMFER = 0.5;
FACE_SLOT_CLEARANCE = 0.30;  // per side, independent of the box connection
FACE_SLOT_DEPTH = 4.5;
FACE_SLOT_CHAMFER = 0.5;
FACE_SOCKET_WALL = 1.6;
FACE_STANDOFF = 10.25;       // original face/backplate spacing
RIM_CLEARANCE = 0.25;
RIM_WALL = 1.6;
RIM_HEIGHT = 1.5;            // ends 0.5 mm behind the visible face
BOTTOM_EDGE_CHAMFER = 0.25;  // back edge of face / bed edge of base
CROSS_LENGTH = 6;
CROSS_WIDTH = 0.5;
PREVIEW_INK = true;           // simulate pen ink; NEVER part of the STL

// --------------------- Support and removable box -----------------------
CENTER_HEIGHT = 115;
SUPPORT_WIDTH = 24;
SUPPORT_THICKNESS = 5;
SUPPORT_OVERLAP = 4;
SUPPORT_BASE_WIDTH = 50;
SUPPORT_BASE_DEPTH = 30;
SUPPORT_BASE_THICKNESS = 4;
TAB_COUNT = 2;
TAB_WIDTH = 8;
TAB_LENGTH = 15;            // footprint depth; insertion is vertically down
TAB_HEIGHT = 4;
TAB_SPACING = 28;
TAB_CHAMFER = 0.5;
BOX_WIDTH = 150;
BOX_DEPTH = 150;
BOX_HEIGHT = 30;
BOX_WALL = 3;
BOX_TOP = 3;
SLOT_CLEARANCE = 0.30;      // per side in both footprint directions
SLOT_CHAMFER = 0.6;

PART = "preview";
$fn = 180;
EPS = 0.01;

// ---------------------- Derived dimensions ----------------------------
FACE_BACK_Z = BASE_THICKNESS + FACE_STANDOFF;
INNER_FACE_Z = FACE_BACK_Z + INNER_THICKNESS;
OUTER_FACE_Z = FACE_BACK_Z + OUTER_THICKNESS;
RING_BORE_DIAMETER = INNER_DIAMETER + 2 * FIT_CLEARANCE;
SUPPORT_HEIGHT = CENTER_HEIGHT - TARGET_DIAMETER / 2
                 - BOX_HEIGHT - SUPPORT_BASE_THICKNESS;
SUPPORT_Y = SUPPORT_THICKNESS / 2 - BASE_THICKNESS;
SLOT_WIDTH = TAB_WIDTH + 2 * SLOT_CLEARANCE;
SLOT_LENGTH = TAB_LENGTH + 2 * SLOT_CLEARANCE;
FACE_SLOT_RADIAL_WIDTH = FACE_TAB_RADIAL_WIDTH + 2 * FACE_SLOT_CLEARANCE;
FACE_SLOT_TANGENTIAL_WIDTH = FACE_TAB_TANGENTIAL_WIDTH + 2 * FACE_SLOT_CLEARANCE;
REST_RADIAL_WIDTH = FACE_SLOT_RADIAL_WIDTH + 2 * (FACE_SLOT_CHAMFER + FACE_SOCKET_WALL);
REST_TANGENTIAL_WIDTH = FACE_SLOT_TANGENTIAL_WIDTH + 2 * (FACE_SLOT_CHAMFER + FACE_SOCKET_WALL);

assert(TARGET_DIAMETER == 100 && INNER_DIAMETER == 55);
assert(MID_DIAMETER == 30 && CENTER_DIAMETER == 15);
assert(SUPPORT_HEIGHT > 0 && SUPPORT_OVERLAP > 2);
assert(TAB_COUNT == 2 && TAB_SPACING + TAB_WIDTH < SUPPORT_BASE_WIDTH);
assert(TAB_LENGTH < SUPPORT_BASE_DEPTH && TAB_HEIGHT < BOX_HEIGHT);
assert(SLOT_CLEARANCE > 0 && SLOT_CHAMFER < BOX_TOP);
assert(TAB_CHAMFER < TAB_HEIGHT && 2 * TAB_CHAMFER < TAB_WIDTH);
assert(BOX_TOP < BOX_HEIGHT && 2 * BOX_WALL < min(BOX_WIDTH, BOX_DEPTH));
assert(RIM_HEIGHT < min(INNER_THICKNESS, OUTER_THICKNESS));
assert(min(INNER_THICKNESS, OUTER_THICKNESS) > GROOVE_DEPTH + 1);
assert(CENTER_DIAMETER > CROSS_LENGTH + GROOVE_WIDTH);
assert(INNER_DIAMETER > MID_DIAMETER + GROOVE_WIDTH);
assert(CENTER_HEIGHT == 115 && REST_COUNT == 3);
assert(FACE_SLOT_CLEARANCE > 0 && FACE_SLOT_DEPTH > FACE_TAB_LENGTH);
assert(FACE_SLOT_DEPTH + FACE_SOCKET_WALL < FACE_STANDOFF);
assert(FACE_TAB_CHAMFER > 0 && FACE_TAB_CHAMFER < FACE_TAB_LENGTH);
assert(2 * FACE_TAB_CHAMFER < min(FACE_TAB_RADIAL_WIDTH, FACE_TAB_TANGENTIAL_WIDTH));
assert(FACE_SLOT_CHAMFER > 0 && FACE_SLOT_CHAMFER < FACE_SLOT_DEPTH);
assert(norm([INNER_REST_RADIUS + REST_RADIAL_WIDTH / 2,
             REST_TANGENTIAL_WIDTH / 2]) < INNER_DIAMETER / 2);
assert(OUTER_REST_RADIUS - REST_RADIAL_WIDTH / 2 > RING_BORE_DIAMETER / 2);
function rest_angle(i) = REST_START_ANGLE + i * 360 / REST_COUNT;
function tab_x(i) = (i - (TAB_COUNT - 1) / 2) * TAB_SPACING;

module face_disc(diameter, thickness)
{
    // Front is Z=0. Keep its exact outline; use slicer elephant-foot
    // compensation rather than changing the optical diameter in CAD.
    rotate_extrude(convexity = 10)
        polygon([[0, 0], [diameter / 2, 0],
                 [diameter / 2, thickness - BOTTOM_EDGE_CHAMFER],
                 [diameter / 2 - BOTTOM_EDGE_CHAMFER, thickness],
                 [0, thickness]]);
}

// Plain rigid tabs in each face's original face-down print coordinates.
module face_tabs(radius, face_thickness)
{
    for (i = [0 : REST_COUNT - 1])
        rotate([0, 0, rest_angle(i)])
            translate([radius, 0, face_thickness])
            {
                translate([-FACE_TAB_RADIAL_WIDTH / 2,
                           -FACE_TAB_TANGENTIAL_WIDTH / 2, -EPS])
                    cube([FACE_TAB_RADIAL_WIDTH, FACE_TAB_TANGENTIAL_WIDTH,
                          FACE_TAB_LENGTH - FACE_TAB_CHAMFER + EPS]);
                translate([0, 0, FACE_TAB_LENGTH - FACE_TAB_CHAMFER])
                    linear_extrude(height = FACE_TAB_CHAMFER,
                        scale = [(FACE_TAB_RADIAL_WIDTH - 2 * FACE_TAB_CHAMFER) / FACE_TAB_RADIAL_WIDTH,
                                 (FACE_TAB_TANGENTIAL_WIDTH - 2 * FACE_TAB_CHAMFER) / FACE_TAB_TANGENTIAL_WIDTH])
                        square([FACE_TAB_RADIAL_WIDTH, FACE_TAB_TANGENTIAL_WIDTH], center = true);
            }
}

// Blind socket, open toward the face. Its floor is 0.5 mm below the tab tip.
module face_slot()
{
    translate([-FACE_SLOT_RADIAL_WIDTH / 2, -FACE_SLOT_TANGENTIAL_WIDTH / 2,
               FACE_BACK_Z - FACE_SLOT_DEPTH])
        cube([FACE_SLOT_RADIAL_WIDTH, FACE_SLOT_TANGENTIAL_WIDTH, FACE_SLOT_DEPTH + EPS]);
    translate([0, 0, FACE_BACK_Z - FACE_SLOT_CHAMFER])
        linear_extrude(height = FACE_SLOT_CHAMFER + EPS,
            scale = [(FACE_SLOT_RADIAL_WIDTH + 2 * (FACE_SLOT_CHAMFER + EPS)) / FACE_SLOT_RADIAL_WIDTH,
                     (FACE_SLOT_TANGENTIAL_WIDTH + 2 * (FACE_SLOT_CHAMFER + EPS)) / FACE_SLOT_TANGENTIAL_WIDTH])
            square([FACE_SLOT_RADIAL_WIDTH, FACE_SLOT_TANGENTIAL_WIDTH], center = true);
}

// Keep the original pedestal locations; each now contains a matching socket.
// Outer pads reach the perimeter and carry short fences, with no front lip.
module rigid_rest(radius, outer = false)
{
    end_x = outer ? TARGET_DIAMETER / 2 + RIM_CLEARANCE + RIM_WALL
                  : radius + REST_RADIAL_WIDTH / 2;
    difference()
    {
        translate([radius - REST_RADIAL_WIDTH / 2, -REST_TANGENTIAL_WIDTH / 2,
                   BASE_THICKNESS - EPS])
            cube([end_x - radius + REST_RADIAL_WIDTH / 2, REST_TANGENTIAL_WIDTH,
                  FACE_BACK_Z - BASE_THICKNESS + EPS]);
        translate([radius, 0, 0]) face_slot();
    }
    if (outer)
        intersection()
        {
            translate([0, 0, FACE_BACK_Z - EPS])
                difference()
                {
                    cylinder(r = TARGET_DIAMETER / 2 + RIM_CLEARANCE + RIM_WALL,
                             h = RIM_HEIGHT + EPS);
                    translate([0, 0, -EPS])
                        cylinder(r = TARGET_DIAMETER / 2 + RIM_CLEARANCE,
                                 h = RIM_HEIGHT + 3 * EPS);
                }
            translate([radius, -REST_TANGENTIAL_WIDTH / 2, FACE_BACK_Z - EPS])
                cube([end_x - radius + EPS, REST_TANGENTIAL_WIDTH,
                      RIM_HEIGHT + 2 * EPS]);
        }
}

module target_base()
{
    union()
    {
        // Original complete 3 mm disc and back-edge chamfer.
        rotate_extrude(convexity = 10)
            polygon([[0, 0], [TARGET_DIAMETER / 2 - BOTTOM_EDGE_CHAMFER, 0],
                     [TARGET_DIAMETER / 2, BOTTOM_EDGE_CHAMFER],
                     [TARGET_DIAMETER / 2, BASE_THICKNESS], [0, BASE_THICKNESS]]);

        for (i = [0 : REST_COUNT - 1])
            rotate([0, 0, rest_angle(i)])
            {
                rigid_rest(OUTER_REST_RADIUS, true);
                rigid_rest(INNER_REST_RADIUS);
            }

        translate([0, 0, BASE_THICKNESS - EPS])
            cylinder(d = 8, h = FACE_BACK_Z - BASE_THICKNESS + EPS);
    }
}

module ring_groove(diameter)
{
    difference()
    {
        cylinder(h = GROOVE_DEPTH + EPS, d = diameter + GROOVE_WIDTH);
        translate([0, 0, -EPS])
            cylinder(h = GROOVE_DEPTH + 3 * EPS, d = diameter - GROOVE_WIDTH);
    }
}

module target_inner()
{
    union()
    {
        difference()
        {
            face_disc(INNER_DIAMETER, INNER_THICKNESS);
            translate([0, 0, -EPS])
            {
                ring_groove(MID_DIAMETER);
                ring_groove(CENTER_DIAMETER);
                translate([-CROSS_LENGTH / 2, -CROSS_WIDTH / 2, 0])
                    cube([CROSS_LENGTH, CROSS_WIDTH, GROOVE_DEPTH + EPS]);
                translate([-CROSS_WIDTH / 2, -CROSS_LENGTH / 2, 0])
                    cube([CROSS_WIDTH, CROSS_LENGTH, GROOVE_DEPTH + EPS]);
            }
        }
        face_tabs(INNER_REST_RADIUS, INNER_THICKNESS);
    }
}

module target_outer_ring()
{
    union()
    {
        difference()
        {
            face_disc(TARGET_DIAMETER, OUTER_THICKNESS);
            translate([0, 0, -EPS])
                cylinder(d = RING_BORE_DIAMETER,
                         h = OUTER_THICKNESS + 2 * EPS);
        }
        face_tabs(OUTER_REST_RADIUS, OUTER_THICKNESS);
    }
}

// Mirroring only Z retains identical XY keying in export and assembly.
module installed_inner(lift = 0)
{
    translate([0, 0, INNER_FACE_Z + lift])
        mirror([0, 0, 1]) target_inner();
}

module installed_outer(lift = 0)
{
    translate([0, 0, OUTER_FACE_Z + lift])
        mirror([0, 0, 1]) target_outer_ring();
}

module preview_ink(lift = 0)
{
    // A visual annotation at the groove floor, not a fourth printed part.
    translate([0, 0, INNER_FACE_Z - GROOVE_DEPTH + EPS + lift])
        color("black")
            linear_extrude(height = EPS)
                union()
                {
                    for (diameter = [MID_DIAMETER, CENTER_DIAMETER])
                        difference()
                        {
                            circle(d = diameter + GROOVE_WIDTH);
                            circle(d = diameter - GROOVE_WIDTH);
                        }
                    square([CROSS_LENGTH, CROSS_WIDTH], center = true);
                    square([CROSS_WIDTH, CROSS_LENGTH], center = true);
                }
}

// Everything below uses assembly/world coordinates (Z vertical).
module place_target()
{
    translate([0, 0, CENTER_HEIGHT]) rotate([90, 0, 0]) children();
}

module target_support()
{
    translate([-SUPPORT_WIDTH / 2, SUPPORT_Y - SUPPORT_THICKNESS / 2,
               BOX_HEIGHT + SUPPORT_BASE_THICKNESS - EPS])
        cube([SUPPORT_WIDTH, SUPPORT_THICKNESS,
              SUPPORT_HEIGHT + SUPPORT_OVERLAP + EPS]);
}

module support_base()
{
    translate([-SUPPORT_BASE_WIDTH / 2, SUPPORT_Y - SUPPORT_BASE_DEPTH / 2,
               BOX_HEIGHT])
        cube([SUPPORT_BASE_WIDTH, SUPPORT_BASE_DEPTH, SUPPORT_BASE_THICKNESS]);
}

module support_tabs()
{
    for (i = [0 : TAB_COUNT - 1])
        translate([tab_x(i), SUPPORT_Y, BOX_HEIGHT - TAB_HEIGHT])
        {
            // Only the insertion tip tapers; remaining sides are straight.
            linear_extrude(height = TAB_CHAMFER,
                           scale = [TAB_WIDTH / (TAB_WIDTH - 2 * TAB_CHAMFER),
                                    TAB_LENGTH / (TAB_LENGTH - 2 * TAB_CHAMFER)])
                square([TAB_WIDTH - 2 * TAB_CHAMFER,
                        TAB_LENGTH - 2 * TAB_CHAMFER], center = true);
            translate([-TAB_WIDTH / 2, -TAB_LENGTH / 2, TAB_CHAMFER - EPS])
                cube([TAB_WIDTH, TAB_LENGTH, TAB_HEIGHT - TAB_CHAMFER + 2 * EPS]);
        }
}

module box_slots()
{
    for (i = [0 : TAB_COUNT - 1])
        translate([tab_x(i), SUPPORT_Y, 0])
        {
            // Plain through slots: 3 mm roof; tab extends 1 mm into cavity.
            translate([-SLOT_WIDTH / 2, -SLOT_LENGTH / 2,
                       BOX_HEIGHT - BOX_TOP - EPS])
                cube([SLOT_WIDTH, SLOT_LENGTH, BOX_TOP + 2 * EPS]);
            translate([0, 0, BOX_HEIGHT - SLOT_CHAMFER])
                linear_extrude(height = SLOT_CHAMFER + EPS,
                    scale = [(SLOT_WIDTH + 2 * (SLOT_CHAMFER + EPS)) / SLOT_WIDTH,
                             (SLOT_LENGTH + 2 * (SLOT_CHAMFER + EPS)) / SLOT_LENGTH])
                    square([SLOT_WIDTH, SLOT_LENGTH], center = true);
        }
}

module target_box()
{
    difference()
    {
        translate([-BOX_WIDTH / 2, SUPPORT_Y - BOX_DEPTH / 2, 0])
            cube([BOX_WIDTH, BOX_DEPTH, BOX_HEIGHT]);
        translate([-BOX_WIDTH / 2 + BOX_WALL,
                   SUPPORT_Y - BOX_DEPTH / 2 + BOX_WALL, -EPS])
            cube([BOX_WIDTH - 2 * BOX_WALL, BOX_DEPTH - 2 * BOX_WALL,
                  BOX_HEIGHT - BOX_TOP + EPS]);
        box_slots();
    }
}

module full_target_support()
{
    union()
    {
        place_target() target_base();
        target_support();
        support_base();
        support_tabs();
    }
}

module assembly_preview()
{
    color([0.20, 0.25, 0.31]) render(convexity = 10) target_box();
    color([0.60, 0.63, 0.67]) render(convexity = 10) full_target_support();
    color("white") render(convexity = 10) place_target() installed_inner();
    color([0.90, 0.12, 0.12]) render(convexity = 10) place_target() installed_outer();
    if (PREVIEW_INK) place_target() preview_ink();
}

module exploded_preview()
{
    // Display separation only; face pieces actually remove towards the front.
    color([0.20, 0.25, 0.31]) render(convexity = 10) target_box();
    translate([0, 0, 25])
        color([0.60, 0.63, 0.67]) render(convexity = 10) full_target_support();
    translate([0, 0, 120])
    {
        color("white") render(convexity = 10) place_target() installed_inner();
        if (PREVIEW_INK) place_target() preview_ink();
    }
    translate([0, 0, 210])
        color([0.90, 0.12, 0.12]) render(convexity = 10) place_target() installed_outer();
}

// Inspection layout: socket openings and both sets of rear tabs face the camera.
module face_connections_preview()
{
    translate([-65, 0, 0])
        color([0.60, 0.63, 0.67]) render(convexity = 10) target_base();
    translate([55, 40, 0])
        color("white") render(convexity = 10) target_inner();
    translate([55, -45, 0])
        color([0.90, 0.12, 0.12]) render(convexity = 10) target_outer_ring();
}

// Expected EMPTY: no static solid-volume overlap. Lift faces by EPS to
// exclude intended zero-volume contact with the seven support surfaces.
module interference_check()
{
    union()
    {
        intersection() { target_base(); installed_inner(EPS); }
        intersection() { target_base(); installed_outer(EPS); }
        intersection() { installed_inner(); installed_outer(); }
        intersection()
        {
            target_box();
            translate([0, 0, EPS]) full_target_support();
        }
    }
}

// Straight vertical insertion AND withdrawal, with rigid geometry only.
module insertion_check()
{
    for (lift = [EPS : 0.5 : TAB_HEIGHT + 1])
        intersection()
        {
            target_box();
            translate([0, 0, lift]) full_target_support();
        }
}

// Conservative continuous sweep along the face normal, from EPS seated
// separation to 5 mm out. Rectangular tab envelopes include the tip chamfer.
module face_travel_envelope(outer = false)
{
    radius = outer ? OUTER_REST_RADIUS : INNER_REST_RADIUS;
    thickness = outer ? OUTER_THICKNESS : INNER_THICKNESS;
    travel = FACE_TAB_LENGTH + 1;
    translate([0, 0, FACE_BACK_Z + EPS])
        linear_extrude(height = thickness + travel)
            difference()
            {
                circle(d = outer ? TARGET_DIAMETER : INNER_DIAMETER);
                if (outer) circle(d = RING_BORE_DIAMETER);
            }
    for (i = [0 : REST_COUNT - 1])
        rotate([0, 0, rest_angle(i)])
            translate([radius - FACE_TAB_RADIAL_WIDTH / 2,
                       -FACE_TAB_TANGENTIAL_WIDTH / 2,
                       FACE_BACK_Z - FACE_TAB_LENGTH + EPS])
                cube([FACE_TAB_RADIAL_WIDTH, FACE_TAB_TANGENTIAL_WIDTH,
                      FACE_TAB_LENGTH + travel]);
}

// Complete rigid insertion/withdrawal against the two groups of sockets.
module face_insertion_check()
{
    union()
    {
        intersection()
        {
            target_base();
            union() { face_travel_envelope(); face_travel_envelope(true); }
        }
        intersection() { installed_outer(); face_travel_envelope(); }
    }
}

// Outer ring can be removed independently while the inner face stays seated.
module outer_removal_check()
{
    intersection() { installed_inner(); face_travel_envelope(true); }
}

// Support must not enter the viewing volume in front of the target face.
module visual_obstruction_check()
{
    intersection()
    {
        union() { target_support(); support_base(); support_tabs(); target_box(); }
        place_target()
            translate([0, 0, INNER_FACE_Z])
                cylinder(d = TARGET_DIAMETER, h = 100);
    }
}

if (PART == "base")
    translate([0, 0, TAB_HEIGHT - BOX_HEIGHT]) full_target_support();
else if (PART == "inner") target_inner();
else if (PART == "outer_ring") target_outer_ring();
else if (PART == "box") translate([0, 0, BOX_HEIGHT]) rotate([180, 0, 0]) target_box();
else if (PART == "exploded") exploded_preview();
else if (PART == "face_connections") face_connections_preview();
else if (PART == "front" || PART == "preview") assembly_preview();
else if (PART == "section")
    intersection()
    {
        assembly_preview();
        translate([0, -100, -EPS]) cube([100, 200, 200]);
    }
else if (PART == "interference") interference_check();
else if (PART == "insertion") insertion_check();
else if (PART == "face_insertion") face_insertion_check();
else if (PART == "outer_removal") outer_removal_check();
else if (PART == "visual_obstruction") visual_obstruction_check();
else if (PART == "dimensions") { }
else assert(false, "Unknown PART selector");

if (PART == "base" || PART == "dimensions")
    echo("DESIGN", [
        ["target_diameters_mm", [TARGET_DIAMETER, INNER_DIAMETER, MID_DIAMETER, CENTER_DIAMETER]],
        ["face_thicknesses_mm", [BASE_THICKNESS, INNER_THICKNESS, OUTER_THICKNESS]],
        ["local_face_back_z_mm", FACE_BACK_Z],
        ["local_face_front_z_mm", INNER_FACE_Z],
        ["ring_bore_mm", RING_BORE_DIAMETER],
        ["face_tab_count_per_part", REST_COUNT],
        ["face_tab_radial_tangential_length_mm", [FACE_TAB_RADIAL_WIDTH, FACE_TAB_TANGENTIAL_WIDTH, FACE_TAB_LENGTH]],
        ["face_slot_radial_tangential_depth_mm", [FACE_SLOT_RADIAL_WIDTH, FACE_SLOT_TANGENTIAL_WIDTH, FACE_SLOT_DEPTH]],
        ["face_slot_clearance_per_side_mm", FACE_SLOT_CLEARANCE],
        ["face_slot_bottom_clearance_mm", FACE_SLOT_DEPTH - FACE_TAB_LENGTH],
        ["face_tab_tip_chamfer_mm", FACE_TAB_CHAMFER],
        ["face_slot_entry_chamfer_mm", FACE_SLOT_CHAMFER],
        ["face_rest_radial_tangential_mm", [REST_RADIAL_WIDTH, REST_TANGENTIAL_WIDTH]],
        ["face_socket_wall_mm", FACE_SOCKET_WALL],
        ["face_connection_radii_mm", [INNER_REST_RADIUS, OUTER_REST_RADIUS]],
        ["face_connection_angles_deg", [for (i = [0 : REST_COUNT - 1]) rest_angle(i)]],
        ["center_height_mm", BOX_HEIGHT + SUPPORT_BASE_THICKNESS + SUPPORT_HEIGHT + TARGET_DIAMETER / 2],
        ["support_width_thickness_exposed_height_mm", [SUPPORT_WIDTH, SUPPORT_THICKNESS, SUPPORT_HEIGHT]],
        ["support_overlap_mm", SUPPORT_OVERLAP],
        ["support_base_size_mm", [SUPPORT_BASE_WIDTH, SUPPORT_BASE_DEPTH, SUPPORT_BASE_THICKNESS]],
        ["tab_size_mm", [TAB_WIDTH, TAB_LENGTH, TAB_HEIGHT]],
        ["tab_centers_xy_mm", [[tab_x(0), SUPPORT_Y], [tab_x(1), SUPPORT_Y]]],
        ["tab_chamfer_mm", TAB_CHAMFER],
        ["slot_size_mm", [SLOT_WIDTH, SLOT_LENGTH, BOX_TOP]],
        ["slot_clearance_per_side_mm", SLOT_CLEARANCE],
        ["slot_entry_chamfer_mm", SLOT_CHAMFER],
        ["box_size_mm", [BOX_WIDTH, BOX_DEPTH, BOX_HEIGHT]],
        ["box_wall_top_mm", [BOX_WALL, BOX_TOP]]]);
