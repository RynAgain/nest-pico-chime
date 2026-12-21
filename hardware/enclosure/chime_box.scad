// Recessed wall box for the Pico doorbell chime. Units: mm.
// Origin: lower-left outer corner of the body, at the drywall face. +z points into the room.
// Export each part with:  openscad -D 'part="box"' -o box.stl chime_box.scad

/* [Part] */
part = "assembly"; // [assembly, box, baffle, faceplate, ear, cutout_template]
show_faceplate = true;
show_box = true;
show_wall = true;
show_parts = true;
explode = 0; // [0:100]

/* [Speaker: measure yours] */
spk_frame_d = 66;       // outer diameter of the front frame
spk_basket_d = 56;      // hole needed through the baffle for the basket and magnet
spk_depth = 30;         // mounting face to back of magnet
spk_front_t = 4;        // frame + foam gasket height in front of the baffle
spk_hole_spacing = 0;   // centre-to-centre of a square screw pattern; 0 = foam tape or glue
spk_hole_d = 3.2;
grille_d = 60;

/* [Box] */
wall = 2.4;
depth = 50;             // behind the drywall face; a 2x4 stud bay is 89 deep
bay_w = 70;             // electronics bay inner width
min_inner_h = 92;
chamber_margin = 8;     // clearance from speaker frame to chamber wall
ledge_w = 6;            // baffle seat width (45-degree underside, prints without supports)
baffle_t = 3;
flange = 7;             // lip around the cutout
flange_t = 4;
corner_r = 4;
cutout_clearance = 1;
wire_hole_d = 10;

/* [Faceplate] */
face_t = 4;
hex_d = 3.2;
hex_pitch = 4.4;
vent_w = 2;
vent_pitch = 6;
magnet_d = 6.2;         // 6 x 3 mm neodymium discs
magnet_h = 3.2;

/* [NeoPixel ring: placeholder, measure yours] */
ring_od = 37;           // outer diameter of the ring PCB
ring_id = 23;           // inner diameter of the ring PCB
ring_t = 3.5;           // PCB plus LEDs
ring_skin = 0.8;        // faceplate left in front of the LEDs; light glows through it (print in white)
ring_clearance = 0.4;
show_glow = false;      // preview the ring lit

/* [Swing ears: M3 x 50 screws] */
ear_channel_d = 6.5;
ear_w = 6;
ear_len = 20;
ear_h = 6;
screw_clear_d = 3.4;
screw_head_d = 6.2;
screw_pilot_d = 2.6;

/* [Drywall preview] */
drywall_t = 12.7;

$fn = 64;

chamber_w = spk_frame_d + 2 * chamber_margin;
inner_h = max(min_inner_h, chamber_w);
body_w = 3 * wall + chamber_w + bay_w;
body_h = 2 * wall + inner_h;
outer_w = body_w + 2 * flange;
outer_h = body_h + 2 * flange;
chamber_x = wall;
bay_x = 2 * wall + chamber_w;
floor_z = -depth + wall;
baffle_z = flange_t - spk_front_t - baffle_t;
baffle_front_z = baffle_z + baffle_t;
spk_c = [chamber_x + chamber_w / 2, wall + inner_h / 2];
bay_c = [bay_x + bay_w / 2, wall + inner_h / 2];
ear_screw_y = body_h / 2;
ear_y0 = ear_screw_y - ear_w / 2 - 0.5;
ear_channel_len = ear_len + 2;
corner_post = 9;
magnet_inset = (flange - wall) / 2;
ring_c = [bay_c[0], wall + inner_h - 6 - ring_od / 2];
vent_top = ring_c[1] - ring_od / 2 - 5;
cutout_w = body_w + cutout_clearance;
cutout_h = body_h + cutout_clearance;

// Placeholder boards: [name, size, position in bay, mount holes relative to board or [] for tape]
pico = ["Pico 2 W", [21, 51, 1.2], [3, 38], [[4.8, 2], [16.2, 2], [4.8, 49], [16.2, 49]]];
perf = ["Perfboard: bridge, cap, opto", [30, 40, 1.6], [30, 50], [[2, 2], [28, 2], [2, 38], [28, 38]]];
amp = ["MAX98357A", [17.8, 19.4, 1.6], [30, 20], []];
buck = ["D36V28F5 buck", [17.8, 20.3, 1.6], [50, 20], []];
terminal = ["Terminal block", [20, 10, 10], [46, 4], []];
boards = [pico, perf, amp, buck, terminal];
standoff_h = 4;
standoff_pilot_d = 2;

chamber_ml = (chamber_w * inner_h - 4 * corner_post * corner_post) * (baffle_z - floor_z) / 1000;
echo(str("Wall cutout: ", cutout_w, " x ", cutout_h, " mm"));
echo(str("Faceplate: ", outer_w, " x ", outer_h, " mm; depth behind wall ", depth, " mm"));
echo(str("Sealed chamber: about ", round(chamber_ml), " mL before the speaker"));

assert(baffle_front_z - spk_depth > floor_z + 2, "Speaker is deeper than the box: raise depth");
assert(chamber_w - 2 * ledge_w > spk_basket_d + 2, "Baffle ledge blocks the speaker basket: raise chamber_margin");
assert(chamber_margin + wall > ear_channel_d + 1, "Ear channel hits the speaker frame: raise chamber_margin");
assert(baffle_z - ledge_w > floor_z + 5, "Box too shallow for the baffle seat");
assert(ring_od + 4 <= bay_w, "NeoPixel ring is wider than the electronics bay: raise bay_w");
assert(vent_top - (wall + 14) >= 2 * vent_pitch, "No room for vents under the ring: raise min_inner_h");
assert(ring_skin < face_t - 1, "ring_skin leaves no pocket for the ring");

module rplate(w, h, t, r) {
    linear_extrude(t) offset(r) offset(-r) square([w, h]);
}

function ear_screw_x(side) = side == 0 ? ear_channel_d / 2 : body_w - ear_channel_d / 2;

function magnet_spots() = [
    [-magnet_inset, -magnet_inset], [body_w + magnet_inset, -magnet_inset],
    [-magnet_inset, body_h + magnet_inset], [body_w + magnet_inset, body_h + magnet_inset]
];

function baffle_screw_spots() = [
    for (x = [corner_post / 2, chamber_w - corner_post / 2], y = [corner_post / 2, inner_h - corner_post / 2])
        [chamber_x + x, wall + y]
];

module ear_liner(side) {
    x0 = side == 0 ? 0 : body_w - ear_channel_d - wall;
    translate([x0, ear_y0 - wall, -depth]) cube([ear_channel_d + wall, ear_channel_len + 2 * wall, depth + flange_t]);
}

module ear_channel(side) {
    x0 = side == 0 ? -1 : body_w - ear_channel_d;
    translate([x0, ear_y0, -depth - 1]) cube([ear_channel_d + 1, ear_channel_len, depth + 1]);
}

module baffle_ledge() {
    translate([chamber_x, wall, 0]) difference() {
        translate([0, 0, baffle_z - ledge_w]) cube([chamber_w, inner_h, ledge_w]);
        hull() {
            translate([0, 0, baffle_z - ledge_w - 0.01]) cube([chamber_w, inner_h, 0.01]);
            translate([ledge_w, ledge_w, baffle_z]) cube([chamber_w - 2 * ledge_w, inner_h - 2 * ledge_w, 0.01]);
        }
    }
    for (x = [0, chamber_w - corner_post], y = [0, inner_h - corner_post])
        translate([chamber_x + x, wall + y, floor_z]) cube([corner_post, corner_post, baffle_z - floor_z]);
}

module standoffs() {
    for (b = boards) {
        pos = [bay_x + b[2][0], wall + b[2][1]];
        if (len(b[3]) > 0) {
            for (h = b[3]) translate([pos[0] + h[0], pos[1] + h[1], floor_z])
                difference() {
                    cylinder(d = standoff_pilot_d + 3.2, h = standoff_h);
                    cylinder(d = standoff_pilot_d, h = standoff_h + 1);
                }
        } else {
            // 1 mm locating pad for double-sided foam tape
            translate([pos[0] - 1, pos[1] - 1, floor_z]) cube([b[1][0] + 2, b[1][1] + 2, 1]);
        }
    }
}

module box() {
    difference() {
        union() {
            difference() {
                union() {
                    translate([0, 0, -depth]) rplate(body_w, body_h, depth, 1);
                    translate([-flange, -flange, 0]) rplate(outer_w, outer_h, flange_t, corner_r);
                }
                translate([chamber_x, wall, floor_z]) cube([chamber_w, inner_h, depth + flange_t]);
                translate([bay_x, wall, floor_z]) cube([bay_w, inner_h, depth + flange_t]);
            }
            for (side = [0, 1]) ear_liner(side);
            baffle_ledge();
            standoffs();
        }
        for (side = [0, 1]) {
            ear_channel(side);
            translate([ear_screw_x(side), ear_screw_y, -1]) cylinder(d = screw_clear_d, h = flange_t + 2);
            translate([ear_screw_x(side), ear_screw_y, flange_t - 2.2]) cylinder(d = screw_head_d, h = 3);
        }
        for (p = baffle_screw_spots()) translate([p[0], p[1], baffle_z - 10]) cylinder(d = screw_pilot_d, h = 11);
        for (p = magnet_spots()) translate([p[0], p[1], flange_t - magnet_h]) cylinder(d = magnet_d, h = magnet_h + 1);
        // doorbell wires in through the back; speaker leads through the divider (seal with hot glue)
        translate([bay_x + 14, wall + 14, -depth - 1]) cylinder(d = wire_hole_d, h = wall + 2);
        translate([bay_x - wall - 1, wall + 12, floor_z + 8]) rotate([0, 90, 0]) cylinder(d = 4, h = wall + 2);
    }
}

module baffle() {
    gap = 0.3;
    liner_depth = ear_channel_d;
    difference() {
        translate([gap, gap, 0]) cube([chamber_w - 2 * gap, inner_h - 2 * gap, baffle_t]);
        translate([spk_c[0] - chamber_x, spk_c[1] - wall, -1]) cylinder(d = spk_basket_d, h = baffle_t + 2);
        for (p = baffle_screw_spots()) translate([p[0] - chamber_x, p[1] - wall, -1]) cylinder(d = 3.2, h = baffle_t + 2);
        translate([-1, ear_y0 - 2 * wall - gap, -1]) cube([liner_depth + 1 + gap, ear_channel_len + 2 * wall + 2 * gap, baffle_t + 2]);
        if (spk_hole_spacing > 0)
            for (dx = [-1, 1], dy = [-1, 1])
                translate([spk_c[0] - chamber_x + dx * spk_hole_spacing / 2, spk_c[1] - wall + dy * spk_hole_spacing / 2, -1])
                    cylinder(d = spk_hole_d, h = baffle_t + 2);
    }
}

module hex_grille(d) {
    n = ceil(d / hex_pitch) + 1;
    for (i = [-n:n], j = [-n:n]) {
        x = j * hex_pitch + (abs(i) % 2) * hex_pitch / 2;
        y = i * hex_pitch * sqrt(3) / 2;
        if (sqrt(x * x + y * y) + hex_d / 2 <= d / 2) translate([x, y]) circle(d = hex_d, $fn = 6);
    }
}

module faceplate() {
    slot_len = bay_w - 24;
    difference() {
        hull() {
            rplate(outer_w, outer_h, face_t - 1, corner_r);
            translate([1, 1, 0]) rplate(outer_w - 2, outer_h - 2, face_t, corner_r - 1);
        }
        translate([spk_c[0] + flange, spk_c[1] + flange, -1]) linear_extrude(face_t + 2) hex_grille(grille_d);
        for (y = [wall + 14:vent_pitch:vent_top])
            translate([bay_c[0] + flange - slot_len / 2, y + flange, -1]) linear_extrude(face_t + 2)
                hull() {
                    circle(d = vent_w, $fn = 16);
                    translate([slot_len, 0]) circle(d = vent_w, $fn = 16);
                }
        for (p = magnet_spots()) translate([p[0] + flange, p[1] + flange, -1]) cylinder(d = magnet_d, h = magnet_h + 1);
        // ring pocket from the back, leaving a thin skin the LEDs shine through
        translate([ring_c[0] + flange, ring_c[1] + flange, -1]) difference() {
            cylinder(d = ring_od + ring_clearance, h = face_t - ring_skin + 1);
            translate([0, 0, -1]) cylinder(d = ring_id - ring_clearance, h = face_t + 2);
        }
        // finger notch on the back of the bottom edge for prying it off
        translate([outer_w / 2 - 12, -1, -1]) cube([24, 3, 2.2]);
    }
}

module ear() {
    difference() {
        hull() {
            cylinder(d = ear_w, h = ear_h);
            translate([ear_len - ear_w, 0, 0]) cylinder(d = ear_w, h = ear_h);
        }
        translate([0, 0, -1]) cylinder(d = screw_pilot_d, h = ear_h + 2);
    }
}

module cutout_template() {
    difference() {
        rplate(outer_w, outer_h, 1.6, corner_r);
        translate([flange - cutout_clearance / 2, flange - cutout_clearance / 2, -1]) cube([cutout_w, cutout_h, 4]);
    }
}

module speaker_dummy() {
    translate([spk_c[0], spk_c[1], baffle_front_z]) {
        color("#222") difference() {
            cylinder(d = spk_frame_d, h = 1.5);
            translate([0, 0, -1]) cylinder(d = spk_basket_d - 6, h = 4);
        }
        color("#333") translate([0, 0, -spk_depth * 0.55]) cylinder(d1 = spk_basket_d * 0.5, d2 = spk_basket_d, h = spk_depth * 0.55);
        color("#555") translate([0, 0, -spk_depth]) cylinder(d = spk_basket_d * 0.55, h = spk_depth * 0.45);
        color("#444") translate([0, 0, -2]) cylinder(d1 = spk_basket_d * 0.3, d2 = spk_basket_d - 6, h = 3);
    }
}

module board_dummies() {
    palette = ["#2ea043", "#3b82c4", "#8b5cf6", "#d4a72c", "#f97316"];
    for (i = [0:len(boards) - 1]) {
        b = boards[i];
        z = floor_z + (len(b[3]) > 0 ? standoff_h : 1);
        color(palette[i]) translate([bay_x + b[2][0], wall + b[2][1], z]) cube(b[1]);
    }
    color("silver") translate([bay_x + pico[2][0] + 7, wall + pico[2][1] - 1, floor_z + standoff_h + 1.2]) cube([7.5, 5, 2.6]);
}

module ring_dummy() {
    translate([ring_c[0], ring_c[1], flange_t + explode - (ring_t - (face_t - ring_skin))]) {
        color("#1f1f1f") difference() {
            cylinder(d = ring_od, h = 1.6);
            translate([0, 0, -1]) cylinder(d = ring_id, h = 4);
        }
        n = 12;
        r = (ring_od + ring_id) / 4;
        for (i = [0:n - 1]) rotate([0, 0, i * 360 / n]) translate([r - 2.5, -2.5, 1.6]) color("#f5f5f5") cube([5, 5, ring_t - 1.6]);
    }
}

module glow() {
    r_mid = (ring_od + ring_id) / 4;
    translate([ring_c[0], ring_c[1], flange_t + explode + face_t + 0.05])
        for (i = [0:11]) rotate([0, 0, -i * 30])
            color([0.25, 0.63, 1, max(0.15, 1 - i / 7)]) linear_extrude(0.2) intersection() {
                difference() { circle(d = ring_od - 1); circle(d = ring_id + 1); }
                polygon([[0, 0], [ring_od, 0], [ring_od * cos(30), ring_od * sin(30)]]);
            }
}

module drywall() {
    color("#f2efe8", 0.35) difference() {
        translate([-60, -60, -drywall_t]) cube([body_w + 120, body_h + 120, drywall_t]);
        translate([-cutout_clearance / 2, -cutout_clearance / 2, -drywall_t - 1]) cube([cutout_w, cutout_h, drywall_t + 2]);
    }
}

module ears_clamped() {
    for (side = [0, 1])
        translate([ear_screw_x(side), ear_screw_y, -drywall_t - ear_h - 0.1 - explode * 0.3])
            rotate([0, 0, side == 0 ? 180 : 0]) color("#ffb000") ear();
    for (side = [0, 1])
        color("silver") translate([ear_screw_x(side), ear_screw_y, flange_t - 50 + 1]) cylinder(d = 3, h = 50);
}

module assembly() {
    if (show_box) color("#e8e8e8") box();
    if (show_parts && show_box) {
        color("#bdbdbd") translate([chamber_x, wall, baffle_z + explode * 0.5]) baffle();
        translate([0, 0, explode * 0.5]) speaker_dummy();
        board_dummies();
        ears_clamped();
    }
    if (show_parts) ring_dummy();
    if (show_faceplate) color("#fafafa") translate([-flange, -flange, flange_t + explode]) faceplate();
    if (show_faceplate && show_glow) glow();
    if (show_wall) drywall();
}

if (part == "assembly") translate([-body_w / 2, -body_h / 2, 0]) assembly();
else if (part == "box") translate([0, 0, depth]) box();
else if (part == "baffle") baffle();
else if (part == "faceplate") translate([0, outer_h, face_t]) rotate([180, 0, 0]) faceplate();
else if (part == "ear") ear();
else if (part == "cutout_template") cutout_template();
