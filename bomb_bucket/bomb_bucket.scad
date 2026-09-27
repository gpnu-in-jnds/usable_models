/* Laboratory mock-object drop-test bucket. Dimensions are millimetres.
 * User-supplied competition reference: nominal diameter 60, height 50,
 * black. The wall, bottom, 66 mm flange and chamfers are LAB DESIGN
 * assumptions, not dimensions attributed to the official Figure 6.
 *
 * Print flat bottom down, Z=0. One connected part, open at the top.
 * Export the default model as one STL; color is preview-only.
 *
 * Height is bottom-to-rim-top, including the 2.5 mm flange band.
 * True mouth-to-floor depth = 50-3 = 47 mm.
 * Straight body depth below the flange = 50-2.5-3 = 44.5 mm.
 * The flange does not obstruct or shorten the 54 mm cylindrical cavity.
 */

// ----------------------- Primary parameters ---------------------------
$fn = 128;

BUCKET_OUTER_DIAMETER = 60;
BUCKET_HEIGHT = 50;

WALL_THICKNESS = 3;
BOTTOM_THICKNESS = 3;

RIM_OUTER_DIAMETER = 66;
RIM_THICKNESS = 2.5;

CHAMFER = 0.8;

BUCKET_INNER_DIAMETER =
    BUCKET_OUTER_DIAMETER - 2 * WALL_THICKNESS;

// ------------------------ Derived geometry ----------------------------
BODY_TOP_Z = BUCKET_HEIGHT - RIM_THICKNESS;
RIM_OVERHANG = (RIM_OUTER_DIAMETER - BUCKET_OUTER_DIAMETER) / 2;
// The external underside rises 1 mm for each 1 mm of radial expansion.
// This 45-degree supporting bevel is separate from the 0.8 mm edge chamfer.
RIM_SUPPORT_HEIGHT = RIM_OVERHANG;
RIM_SUPPORT_START_Z = BODY_TOP_Z - RIM_SUPPORT_HEIGHT;
INTERNAL_DEPTH = BUCKET_HEIGHT - BOTTOM_THICKNESS;
EPS = 0.01;

assert(BUCKET_OUTER_DIAMETER > 0 && BUCKET_HEIGHT > 0);
assert(WALL_THICKNESS > 0 && BUCKET_INNER_DIAMETER > 0);
assert(BOTTOM_THICKNESS > 0 && BOTTOM_THICKNESS < BODY_TOP_Z);
assert(RIM_OUTER_DIAMETER > BUCKET_OUTER_DIAMETER);
assert(RIM_SUPPORT_START_Z > BOTTOM_THICKNESS);
assert(CHAMFER > 0 && CHAMFER < RIM_THICKNESS);
assert(RIM_OUTER_DIAMETER / 2 - CHAMFER > BUCKET_INNER_DIAMETER / 2);

// Solid outer body blank. The final shared difference opens the cavity.
module bucket_body()
{
    cylinder(d = BUCKET_OUTER_DIAMETER, h = BODY_TOP_Z + EPS);
}

// Solid flange blank, overlapping the body throughout the support bevel.
// No face-only union or separate floating ring is used.
module bucket_rim()
{
    rotate_extrude(convexity = 10)
        polygon([
            [0, RIM_SUPPORT_START_Z],
            [BUCKET_OUTER_DIAMETER / 2, RIM_SUPPORT_START_Z],
            [RIM_OUTER_DIAMETER / 2, BODY_TOP_Z],
            [RIM_OUTER_DIAMETER / 2, BUCKET_HEIGHT - CHAMFER],
            [RIM_OUTER_DIAMETER / 2 - CHAMFER, BUCKET_HEIGHT],
            [0, BUCKET_HEIGHT]
        ]);
}

module bomb_bucket()
{
    difference()
    {
        union()
        {
            bucket_body();
            bucket_rim();
        }

        // One straight bore passes fully through the rim. Exactly 3 mm
        // remains at the bottom; there is no taper, lip, post or inner rib.
        translate([0, 0, BOTTOM_THICKNESS])
            cylinder(d = BUCKET_INNER_DIAMETER,
                     h = INTERNAL_DEPTH + EPS);
    }
}

color("black") bomb_bucket();
