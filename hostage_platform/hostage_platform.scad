/* Existing three-section platform, mm.
 * PRINT coordinates unchanged: visible top Z=0, open bottom Z=100.
 * Upright previews invert Z; tabs point down in upright coordinates.
 * PART: left | middle | right | assembly | exploded | underside | joint
 * Checks: interference | insertion_left | insertion_right
 */
TOTAL_LENGTH = 400;
PLATFORM_WIDTH = 150;
PLATFORM_HEIGHT = 100;
LEFT_LENGTH = 125;
MIDDLE_LENGTH = 150;
RIGHT_LENGTH = 125;
TOP_THICKNESS = 3;
WALL_THICKNESS = 3;

FIT_CLEARANCE = 0.30;
INSERT_WIDTH = 12;             // Y
INSERT_THICKNESS = 4;          // X
INSERT_DEPTH = 18;             // includes the tip lead-in
SLOT_DEPTH = 20;               // below the seating shoulder
INSERT_CHAMFER = 0.8;
JOINT_OFFSET_FROM_EDGE = 30;
SLOT_WIDTH = INSERT_WIDTH + 2 * FIT_CLEARANCE;
SLOT_THICKNESS = INSERT_THICKNESS + 2 * FIT_CLEARANCE;
SLOT_ENTRY_CHAMFER = INSERT_CHAMFER;

// Existing exterior seam allowance retained.
SEAM_GAP = 0.5;
ROOT_THICKNESS = 2 * TOP_THICKNESS;
ROOT_SIDE_MARGIN = 2;
ROOT_ANCHOR_LENGTH = 2 * WALL_THICKNESS;
INSERT_CENTER_X = WALL_THICKNESS + FIT_CLEARANCE
                  + SLOT_ENTRY_CHAMFER + INSERT_THICKNESS / 2;
ROOT_LENGTH = INSERT_CENTER_X + INSERT_THICKNESS/2 + ROOT_SIDE_MARGIN;
ROOT_WIDTH = INSERT_WIDTH + 2 * ROOT_SIDE_MARGIN;
RECEIVER_LENGTH = ROOT_LENGTH + FIT_CLEARANCE + WALL_THICKNESS;
RECEIVER_WIDTH = ROOT_WIDTH + 2 * FIT_CLEARANCE + 2 * WALL_THICKNESS;
EXPLODE_LIFT = 30;
PART = "assembly";
EPS = 0.01;

assert(LEFT_LENGTH + MIDDLE_LENGTH + RIGHT_LENGTH == TOTAL_LENGTH);
assert(SLOT_DEPTH > INSERT_DEPTH);
assert(ROOT_THICKNESS + SLOT_DEPTH + WALL_THICKNESS < PLATFORM_HEIGHT);
assert(INSERT_CHAMFER * 2 < min(INSERT_WIDTH, INSERT_THICKNESS));
assert(FIT_CLEARANCE > 0);
assert(JOINT_OFFSET_FROM_EDGE > RECEIVER_WIDTH/2 + WALL_THICKNESS);
assert(PLATFORM_WIDTH > 2 * JOINT_OFFSET_FROM_EDGE + RECEIVER_WIDTH);
assert(MIDDLE_LENGTH > 2 * RECEIVER_LENGTH + SEAM_GAP);

function joint_y(i) = i == 0 ? JOINT_OFFSET_FROM_EDGE
                            : PLATFORM_WIDTH - JOINT_OFFSET_FROM_EDGE;

// A channel shell with open section ends. Only the two global end sections
// receive end walls; there are no transverse full walls at the two seams.
module platform_shell(length)
{
    union()
    {
        cube([length, PLATFORM_WIDTH, TOP_THICKNESS]);
        cube([length, WALL_THICKNESS, PLATFORM_HEIGHT]);
        translate([0, PLATFORM_WIDTH - WALL_THICKNESS, 0])
            cube([length, WALL_THICKNESS, PLATFORM_HEIGHT]);
    }
}

// Origin is the female end face; +X points into MIDDLE.
// The cap fills the seam-edge recess flush, leaving a 0.30 mm fitting seam.
module insert_pin()
{
    translate([INSERT_CENTER_X-INSERT_THICKNESS/2, -INSERT_WIDTH/2,
               ROOT_THICKNESS-EPS])
        cube([INSERT_THICKNESS, INSERT_WIDTH,
              INSERT_DEPTH-INSERT_CHAMFER+EPS]);
    hull()
    {
        translate([INSERT_CENTER_X-INSERT_THICKNESS/2, -INSERT_WIDTH/2,
                   ROOT_THICKNESS+INSERT_DEPTH-INSERT_CHAMFER-EPS])
            cube([INSERT_THICKNESS, INSERT_WIDTH, EPS]);
        translate([INSERT_CENTER_X-INSERT_THICKNESS/2+INSERT_CHAMFER,
                   -INSERT_WIDTH/2+INSERT_CHAMFER,
                   ROOT_THICKNESS+INSERT_DEPTH-EPS])
            cube([INSERT_THICKNESS-2*INSERT_CHAMFER,
                  INSERT_WIDTH-2*INSERT_CHAMFER, EPS]);
    }
}

module vertical_insert_tabs(sweep = 0)
{
    for (i = [0:1]) translate([0,joint_y(i),0])
    {
        translate([-SEAM_GAP-ROOT_ANCHOR_LENGTH, -ROOT_WIDTH/2, -sweep])
            cube([SEAM_GAP+ROOT_ANCHOR_LENGTH+ROOT_LENGTH,
                  ROOT_WIDTH, ROOT_THICKNESS+sweep]);
        // Convex pin: endpoint hull is its exact continuous vertical sweep.
        hull()
        {
            insert_pin();
            translate([0,0,-sweep]) insert_pin();
        }
    }
}

// Positive local material around each slot.
module slot_bodies()
{
    for (i = [0:1])
        translate([0,joint_y(i)-RECEIVER_WIDTH/2,0])
            cube([RECEIVER_LENGTH, RECEIVER_WIDTH,
                  ROOT_THICKNESS+SLOT_DEPTH+WALL_THICKNESS]);
}

// Negative volumes open upward in upright coordinates.
module deep_insert_slots()
{
    for (i = [0:1]) translate([0,joint_y(i),0])
    {
        translate([-EPS,-ROOT_WIDTH/2-FIT_CLEARANCE,-EPS])
            cube([ROOT_LENGTH+FIT_CLEARANCE+EPS,
                  ROOT_WIDTH+2*FIT_CLEARANCE, ROOT_THICKNESS+EPS]);
        translate([INSERT_CENTER_X-SLOT_THICKNESS/2,-SLOT_WIDTH/2,
                   ROOT_THICKNESS-EPS])
            cube([SLOT_THICKNESS,SLOT_WIDTH,SLOT_DEPTH+EPS]);
        hull()
        {
            translate([INSERT_CENTER_X-SLOT_THICKNESS/2-SLOT_ENTRY_CHAMFER,
                       -SLOT_WIDTH/2-SLOT_ENTRY_CHAMFER,ROOT_THICKNESS-EPS])
                cube([SLOT_THICKNESS+2*SLOT_ENTRY_CHAMFER,
                      SLOT_WIDTH+2*SLOT_ENTRY_CHAMFER,EPS]);
            translate([INSERT_CENTER_X-SLOT_THICKNESS/2,-SLOT_WIDTH/2,
                       ROOT_THICKNESS+SLOT_ENTRY_CHAMFER-EPS])
                cube([SLOT_THICKNESS,SLOT_WIDTH,EPS]);
        }
    }
}

// Existing shell/end caps, with only local joint additions and cuts.
module section(length, female_left = false, female_right = false,
               male_left = false, male_right = false,
               left_cap = false, right_cap = false)
{
    start_x = left_cap ? 0 : SEAM_GAP/2;
    end_x = length - (right_cap ? 0 : SEAM_GAP/2);
    difference()
    {
        union()
        {
            translate([start_x,0,0]) platform_shell(end_x-start_x);
            if (left_cap) cube([WALL_THICKNESS,PLATFORM_WIDTH,PLATFORM_HEIGHT]);
            if (right_cap)
                translate([length-WALL_THICKNESS,0,0])
                    cube([WALL_THICKNESS,PLATFORM_WIDTH,PLATFORM_HEIGHT]);
            if (female_left) translate([start_x,0,0]) slot_bodies();
            if (female_right) translate([end_x,0,0]) mirror([1,0,0]) slot_bodies();
            if (male_right) translate([length+SEAM_GAP/2,0,0]) vertical_insert_tabs();
            if (male_left) translate([-SEAM_GAP/2,0,0]) mirror([1,0,0]) vertical_insert_tabs();
        }
        if (female_left) translate([start_x,0,0]) deep_insert_slots();
        if (female_right) translate([end_x,0,0]) mirror([1,0,0]) deep_insert_slots();
    }
}

module left_section()
{
    section(LEFT_LENGTH, male_right=true, left_cap=true);
}

module middle_section()
{
    section(MIDDLE_LENGTH, female_left=true, female_right=true);
}

module right_section()
{
    section(RIGHT_LENGTH, male_left=true, right_cap=true);
}

module upright()
{
    translate([0,0,PLATFORM_HEIGHT]) mirror([0,0,1]) children();
}

module positioned_sections(lift = 0)
{
    translate([0,0,-lift]) color("silver") render(convexity=10) left_section();
    translate([LEFT_LENGTH,0,0])
        color("dimgray") render(convexity=10) middle_section();
    translate([LEFT_LENGTH+MIDDLE_LENGTH,0,-lift])
        color("silver") render(convexity=10) right_section();
}

module assembly_preview()
{
    upright() positioned_sections();
}

module exploded_preview()
{
    upright() positioned_sections(EXPLODE_LIFT);
}

module interference_check()
{
    intersection()
    {
        left_section();
        translate([LEFT_LENGTH,0,0]) middle_section();
    }
    intersection()
    {
        translate([LEFT_LENGTH,0,0]) middle_section();
        translate([LEFT_LENGTH+MIDDLE_LENGTH,0,0]) right_section();
    }
}

module insertion_check(right = false)
{
    // Continuous conservative sweep of the ENTIRE moving section.
    // Swept shell AABB encloses the shell. Caps/pins use exact sweeps.
    // MIDDLE is fixed. Beyond 30 mm lift all pins have already cleared.
    intersection()
    {
        translate([LEFT_LENGTH,0,0]) middle_section();
        union()
        {
            if (!right)
            {
                translate([0,0,-EXPLODE_LIFT])
                    cube([LEFT_LENGTH-SEAM_GAP/2,PLATFORM_WIDTH,
                          PLATFORM_HEIGHT+EXPLODE_LIFT]);
                translate([LEFT_LENGTH+SEAM_GAP/2,0,0])
                    vertical_insert_tabs(EXPLODE_LIFT);
            }
            else
            {
                translate([LEFT_LENGTH+MIDDLE_LENGTH+SEAM_GAP/2,0,-EXPLODE_LIFT])
                    cube([RIGHT_LENGTH-SEAM_GAP/2,PLATFORM_WIDTH,
                          PLATFORM_HEIGHT+EXPLODE_LIFT]);
                translate([LEFT_LENGTH+MIDDLE_LENGTH-SEAM_GAP/2,0,0])
                    mirror([1,0,0]) vertical_insert_tabs(EXPLODE_LIFT);
            }
        }
    }
}

if (PART == "left") left_section();
else if (PART == "middle") middle_section();
else if (PART == "right") right_section();
else if (PART == "assembly") assembly_preview();
else if (PART == "exploded") exploded_preview();
else if (PART == "underside") positioned_sections(EXPLODE_LIFT);
else if (PART == "joint")
    upright()
    {
        translate([0,0,-EXPLODE_LIFT]) color("silver") vertical_insert_tabs();
        color("dimgray") difference() { slot_bodies(); deep_insert_slots(); }
    }
else if (PART == "interference") interference_check();
else if (PART == "insertion_left") insertion_check();
else if (PART == "insertion_right") insertion_check(true);
else assert(false, "Unknown PART selector");
