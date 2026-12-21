// Recessed in-wall enclosure for a NuTone KA-10 door chime (the "keep the mechanical chime" option).
// Chime size: Broan-NuTone replacement mechanism, 6.75 x 4.75 x 1.75 in. The KA-10's own depth and
// mounting-hole pattern are not measured yet; the 8 mm back plate is solid so you drill to match.
// Units: mm. z = 0 is the drywall surface; +z points into the room.
// Export: openscad -D 'part="box"' -o box.stl ka10_box.scad

/* [Part] */
part = "box"; // [box, ring, cover, assembly, installed, exploded, section]
explode = 70;

/* [Chime] */
chime_w = 171.45;
chime_h = 120.65;
chime_d = 44.45;
tone_bar_y = 48;   // tone bars sit ~12 mm in from the top and bottom edges

/* [Fit] */
side_clear = 12;   // also leaves room for the corner magnet posts
front_clear = 5;   // air gap between chime face and cover
tol = 0.4;

/* [Wall finish] */
style = "mud"; // [mud, trim]
drywall = 12.7;
flange_w = 22;
flange_t = 1.2;
trim_w = 12;
trim_t = 3;
trim_chamfer = 2;

/* [Shell] */
wall = 2.4;
back = 8;  // Solid rear mounting plate: transfer the chime hole pattern before drilling.
cover_t = 3;
collar = 3;
post = 10;
magnet_d = 6.3;    // 6 x 3 mm neodymium discs
magnet_h = 3.2;
cover_magnet_h = 2.2; // blind pocket for a 6 x 2 mm disc keeps the face unbroken
wire_d = 14;
screw_d = 4.5;
stud_depth = 89;

/* [Grille] */
grille = "bars"; // [bars, field, none]
reveal = 1;        // shadow gap around the cover, per side
hole_d = 2;
hole_pitch = 5;
bar_rows = 2;
bar_len = 120;
field_w = 60;
field_h = 40;

$fn = 48;

in_w = chime_w + 2*side_clear;
in_h = chime_h + 2*side_clear;
out_w = in_w + 2*wall;
out_h = in_h + 2*wall;

ring_t  = style == "mud" ? flange_t : trim_t;
ring_w  = style == "mud" ? flange_w : trim_w;
face_z  = style == "mud" ? 0 : trim_t;          // z = 0 is the drywall surface
ledge_z = face_z - cover_t;                      // where the cover rests
back_z  = ledge_z - front_clear - chime_d - back;
collar_top = face_z - ring_t;

assert(-back_z <= stud_depth, str("Box is ", -back_z, " mm deep; wall cavity is ", stud_depth));

module rrect(w, h, r) { offset(r) offset(-r) square([w, h], center = true); }

module box() {
    difference() {
        union() {
            translate([0, 0, back_z]) linear_extrude(face_z - back_z) rrect(out_w, out_h, 3);
            // 45-degree collar: prints without support and carries the ring
            hull() {
                translate([0, 0, collar_top - collar - 0.01]) linear_extrude(0.01) rrect(out_w, out_h, 3);
                translate([0, 0, collar_top - 0.01]) linear_extrude(0.01) rrect(out_w + 2*collar, out_h + 2*collar, 3 + collar);
            }
        }
        translate([0, 0, back_z + back]) linear_extrude(face_z - back_z) rrect(in_w, in_h, 1.5);
        translate([-in_w/2 + 25, -in_h/2 + 25, back_z - 1]) cylinder(d = wire_d, h = back + 2);
        // side holes for screwing into an adjacent stud
        for (sx = [-1, 1], z = [back_z + back + 10, collar_top - collar - 10])
            translate([sx * out_w/2, 0, z]) rotate([0, 90, 0]) cylinder(d = screw_d, h = wall*3, center = true);
    }
    post_join = 0.05; // Overlap the side walls so STL export does not collapse touching faces.
    for (sx = [-1, 1], sy = [-1, 1])
        translate([sx * (in_w/2 - post/2), sy * (in_h/2 - post/2), 0])
            difference() {
                translate([-post/2 - (sx < 0 ? post_join : 0),
                           -post/2 - (sy < 0 ? post_join : 0), back_z + back - 0.01])
                    cube([post + post_join, post + post_join, ledge_z - back_z - back]);
                translate([0, 0, ledge_z - magnet_h]) cylinder(d = magnet_d, h = magnet_h + 1);
            }
}

module ring() {
    oz = collar_top;
    difference() {
        if (style == "mud")
            translate([0, 0, oz]) linear_extrude(ring_t) rrect(out_w + 2*ring_w, out_h + 2*ring_w, 4);
        else
            hull() {
                translate([0, 0, oz]) linear_extrude(0.01) rrect(out_w + 2*ring_w, out_h + 2*ring_w, 4);
                translate([0, 0, oz + ring_t - 0.01]) linear_extrude(0.01)
                    rrect(out_w + 2*(ring_w - trim_chamfer), out_h + 2*(ring_w - trim_chamfer), 4);
            }
        translate([0, 0, oz - 1]) linear_extrude(ring_t + 2) rrect(out_w + tol, out_h + tol, 3);
        if (style == "mud")  // keys the joint compound
            for (sx = [-1, 1], i = [-6:6]) {
                translate([i * (out_w/14), sx * (out_h/2 + ring_w/2 + 2), oz - 1]) cylinder(d = 4, h = ring_t + 2);
            }
    }
}

module holes(w, rows, y0) {
    n = floor(w / hole_pitch);
    for (j = [0:rows-1], i = [0:n])
        translate([-n*hole_pitch/2 + i*hole_pitch, y0 + (j - (rows-1)/2) * hole_pitch, ledge_z - 1])
            cylinder(d = hole_d, h = cover_t + 2, $fn = 16);
}

module cover() {
    cw = in_w - 2*reveal;
    ch = in_h - 2*reveal;
    difference() {
        translate([0, 0, ledge_z]) linear_extrude(cover_t) rrect(cw, ch, 1);
        // holes sit over the tone bars so the strike sound exits directly
        if (grille == "bars")
            for (sy = [-1, 1]) holes(bar_len, bar_rows, sy * tone_bar_y);
        if (grille == "field")
            holes(field_w, floor(field_h / hole_pitch) + 1, 0);
        for (sx = [-1, 1], sy = [-1, 1])
            translate([sx * (in_w/2 - post/2), sy * (in_h/2 - post/2), ledge_z - 1]) cylinder(d = magnet_d, h = cover_magnet_h + 1);
    }
}

echo(str("Box outer ", out_w, " x ", out_h, " mm, depth into wall ", -back_z, " mm"));
echo(str("Drywall cutout ", out_w + 2*collar + 1, " x ", out_h + 2*collar + 1, " mm"));
echo(str("Ring ", out_w + 2*ring_w, " x ", out_h + 2*ring_w, " mm"));


// Preview only: outer envelope of the chime is dimensioned, its internals are illustrative.
module chime_dummy() {
    z0 = back_z + back;
    face = z0 + chime_d;
    color([0.17, 0.18, 0.19]) translate([-chime_w / 2, -chime_h / 2, z0]) cube([chime_w, chime_h, 3]);
    for (sy = [-1, 1]) {
        color([0.15, 0.16, 0.17]) translate([-chime_w / 2, sy * (chime_h / 2 - 1.5) - 1.5, z0]) cube([chime_w, 3, 23]);
        color([0.62, 0.64, 0.65]) translate([-79, sy * tone_bar_y - 1, face - 7]) cube([158, 2, 7]);
    }
    for (sx = [-1, 1]) {
        color([0.22, 0.23, 0.24]) translate([sx * 59 - 21, -37, z0 + 3]) cube([42, 74, 31]);
        color([0.85, 0.84, 0.78]) translate([sx * 10.5, -5, face - 10]) rotate([-90, 0, 0]) cylinder(d = 3.5, h = 42);
    }
    color([0.64, 0.31, 0.21]) translate([-24, -35, z0 + 12]) cube([48, 34, 5]);
}

module drywall_dummy() {
    cut_w = out_w + 2 * collar + 1;
    cut_h = out_h + 2 * collar + 1;
    color("#f2efe8", 0.4) difference() {
        translate([0, 0, -ring_t - drywall / 2 + (style == "mud" ? 0 : ring_t)]) cube([out_w + 160, out_h + 140, drywall], center = true);
        cube([cut_w, cut_h, 80], center = true);
    }
}

module half() {
    difference() {
        children();
        translate([-300, -300, -150]) cube([600, 300, 300]);
    }
}

if (part == "box") box();
else if (part == "ring") ring();
else if (part == "cover") cover();
else if (part == "installed") { drywall_dummy(); color("lightgray") box(); color("tan") ring(); color("white") cover(); }
else if (part == "exploded") {
    color("lightgray") box(); color("tan") translate([0, 0, explode * 0.5]) ring();
    translate([0, 0, explode]) chime_dummy(); color("white") translate([0, 0, explode * 2]) cover();
}
else if (part == "section") { half() color("lightgray") box(); half() color("tan") ring(); half() chime_dummy(); half() color("white") cover(); half() drywall_dummy(); }
else { color("lightgray") box(); color("tan") ring(); chime_dummy(); }
