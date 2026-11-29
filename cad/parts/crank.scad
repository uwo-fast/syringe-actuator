/**
 * @file crank.scad
 * @brief The crank: a hub pressed onto the motor D-shaft and an arm out to the crank pin
 * @author Cameron K. Brooks
 * @copyright 2026
 *
 * The rod turns on a boss on the top face; the pin screw clamps a washer on the boss, not the rod.
 * Blind D-bore: when pressed on, the crank stops on the tip of the shaft, which sets its height.
 * Clamp screw: an M3 socket-head screw through a lobe on the back of the hub (away from the pin) and
 * an M3 square nut in a slot from the top, onto the flat of the shaft; a hex nut turns in the slot.
 * The steel-on-steel contact carries the torque and holds the crank down. The printed D alone (keyed
 * by a 0.5 mm flat) wore round in an hour of reversing load, in PETG on an N20.
 * z = 0 at the underside, shaft on the z axis, pin on +x. Prints in the orientation shown.
 */

include <../lib/struct.scad>;

// tap: self-tapping hole for the pin screw. throw: shaft axis to pin axis.
// press: per side, printed bore on the steel shaft. h: underside to the top face the rod lies on.
// boss: the pin boss [d, h]. bore: blind bore depth, how far the shaft enters the crank.
// end_d: the pin end, equal to the rod width. set, nut: clamp screw and its nut, in a slot from the top.
// fit: per side, around them. web: shaft flat to nut. skin: lobe past the nut. floor: under the nut slot.
// hub_d: hub width. set_lengths: stock clamp screw lengths. The screw's head seats on the back of the
// lobe, so the shortest that reaches the shaft flat from there is chosen.
function crank_spec(
    motor,
    tap,
    press,
    throw,
    h,
    boss,
    bore,
    end_d,
    set,
    nut,
    fit,
    web = 1.5,
    skin = 3,
    floor = 0.6,
    hub_d = 12,
    set_lengths = [3, 4, 5, 6, 8, 10, 12]
) =
    let (
        flat_y = get(motor, "shaft_flat") - get(motor, "shaft_d") / 2,
        // bottom of the D: where the flat on the shaft starts, or the underside of the crank
        d0 = has(motor, "flat_l") ? max(0, bore - get(motor, "flat_l")) : 0,
        set_z = max(get(nut, "s") / 2 + fit + floor, (d0 + bore) / 2),
        // the nut slot, and the end of the lobe, measured back from the shaft axis
        slot = [flat_y + web, flat_y + web + get(nut, "m") + 2 * fit],
        back = slot[1] + skin,
        set_l = min([for (l = set_lengths) if (l >= back - flat_y) l])
    ) assert(set_z + get(set, "d") / 2 <= bore + 1, "the clamp screw sits above the shaft's tip")
    assert(get(nut, "e") + 2 * fit + 2 * 1.5 <= hub_d, "the hub is too narrow round the nut's slot")
    [
        ["name", "crank"],
        ["motor", motor],
        ["tap", tap],
        ["press", press],
        ["throw", throw],
        ["h", h],
        ["boss", boss],
        ["bore", bore],
        ["hub_d", hub_d],
        ["end_d", end_d],
        ["set", set],
        ["nut", nut],
        ["fit", fit],
        ["set_z", set_z],
        ["slot", slot],
        ["back", back],
        // clamp screw length: the shortest that reaches the flat from the back of the lobe
        ["set_l", set_l],
    ];

// The D section of the shaft, grown by press all round: round d, flat at shaft_flat across.
module d_shaft(motor, press) {
    d = get(motor, "shaft_d");
    flat = get(motor, "shaft_flat") - d / 2 + press;
    intersection() {
        circle(d=d + 2 * press);
        translate([-d, -d]) square([2 * d, d + flat]);
    }
}

module crank(s) {
    h = get(s, "h");
    throw = get(s, "throw");
    boss = get(s, "boss");
    difference() {
        union() {
            // the arm, and the lobe behind the hub that holds the clamp screw
            linear_extrude(h) hull() {
                    translate([-get(s, "back") + get(s, "hub_d") / 2, 0]) circle(d=get(s, "hub_d"));
                    translate([throw, 0]) circle(d=get(s, "end_d"));
                }
            translate([throw, 0, h - 1]) cylinder(d=boss[0], h=boss[1] + 1);
        }
        // D only as far as the flat on the shaft extends (on a GA25 it stops short of the bushing); round below.
        // The flat faces -x, towards the clamp screw.
        m = get(s, "motor");
        bore = get(s, "bore");
        if (has(m, "flat_l") && get(m, "flat_l") < bore) {
            fl = get(m, "flat_l");
            translate([0, 0, -1]) cylinder(d=get(m, "shaft_d") + 2 * get(s, "press"), h=bore - fl + 1);
            translate([0, 0, bore - fl - 0.5]) linear_extrude(fl + 0.5) rotate(90) d_shaft(m, get(s, "press"));
        }
        else
            translate([0, 0, -1]) linear_extrude(bore + 1) rotate(90) d_shaft(m, get(s, "press"));
        translate([throw, 0, -1]) cylinder(d=get(s, "tap"), h=h + boss[1] + 2);
        // the clamp screw hole back along -x through the lobe, and the nut slot across it, open at the top
        fit = get(s, "fit");
        nut = get(s, "nut");
        slot = get(s, "slot");
        translate([0, 0, get(s, "set_z")]) rotate([0, -90, 0])
                cylinder(d=get(get(s, "set"), "clear"), h=get(s, "back") + 1);
        translate([-slot[1], -get(nut, "e") / 2 - fit, get(s, "set_z") - get(nut, "s") / 2 - fit])
            cube([slot[1] - slot[0], get(nut, "e") + 2 * fit, h]);
    }
}
