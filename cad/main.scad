/**
 * @file main.scad
 * @brief The syringe actuator: the layout, the assembly, and each printed part in its print orientation
 * @author Cameron K. Brooks
 * @copyright 2026
 *
 * The only file that draws geometry. Use the Customizer, or -D:
 *   openscad -D 'part="crank"' -o crank.stl cad/main.scad
 * View > Animate turns the assembly; `angle` sets the start angle. `report` echoes the screws and the
 * derived dimensions.
 *
 * In-line crank-slider: the motor shaft is vertical and on the line of the syringe axis, so the crank,
 * rod and plunger move in one horizontal plane. The rod lies on the top face of the crank and on the
 * clip tongue, both at axis height. Its ends turn on bosses clamped by the pin screws through washers.
 * The clip sled runs between the frame rails, which take the side load from the rod off the plunger.
 * Numbers in layout() without a derivation are design choices, and each has a comment saying why.
 *
 * Coordinates: x along the syringe axis, 0 at the rear face of the flange, nozzle towards -x;
 * z = 0 at the underside of the plate. Crank angle a = 0: pin towards +x, plunger pulled out;
 * a = 180: plunger pushed in. Purchased parts are drawn from catalog dimensions, simplified.
 */

include <purchased/syringes.scad>;
include <purchased/motors.scad>;
include <parts/frame.scad>;
include <parts/crank.scad>;
include <parts/rod.scad>;
include <parts/clip.scad>;
include <parts/body.scad>;
include <parts/cradle.scad>;
include <lib/section.scad>;

// Customizer: one line per setting, with its dropdown values in the comment after it.
/* [View] */
part = "assembly"; // [assembly, housed, frame, crank, rod, clip, body, lid, cap, cradle, front_plate, ring_test, report]
syringe = "3ml"; // [1ml, 3ml, 5ml-gnr1, 5ml-gnr2, 5ml-gnr1-ga25, 5ml-gnr2-ga25, 10ml, 20ml, 30ml]
motor = "auto"; // [auto, n20, ga25]
angle = 180; // [0:5:355]
show_bought = true;
section = "none"; // [none, x, y, z]
section_at = 0; // [-100:1:300]

/* [Print] */
fit = 0.2; // per side: clearance of a printed pocket around purchased stock
press = 0.05; // per side: crank bore on the steel shaft
hole = 0.1; // per side: a small self-tapping screw hole, which prints undersize
wall = 3; // frame walls on either side of the flange slot and past the motor
grip = 0.15; // per side: how far the clip lips reach over the push-button; more holds it tighter
ring_grip = 0.5; // per side: how much narrower the snap ring opening is than the barrel; more holds it tighter

/* [Hidden] */
$fn = 48;

// The layout is computed inside draw(), not at file scope. A project that `use`s this file re-runs
// every top-level assignment on each call into it, and the layout costs about 0.4 s.
draw(actuator(syringe, motor));

// The assembly with or without the body, or each printed part in its print orientation; sectioned if requested.
module draw(L) section(section, section_at) {
        if (part == "assembly" || part == "housed")
            assembly(L, angle + 360 * $t, bought=show_bought, body=part == "housed");
        else if (part == "frame")
            frame(get(L, "frame"));
        else if (part == "crank")
            crank(get(L, "crank"));
        else if (part == "rod")
            rod(get(L, "rod"));
        else if (part == "clip")
            translate([0, 0, get(get(L, "clip"), "half_w")]) clip(get(L, "clip"));
        else if (part == "body")
            let (b = get(L, "body")) rotate([0, -90, 0]) translate([-get(b, "x")[0] + get(b, "end_t"), 0, 0]) body(b);
        else if (part == "lid")
            let (b = get(L, "body")) translate([-get(b, "x")[1], 0, get(b, "T") + get(b, "wall") + get(b, "lid")[0]])
                rotate([180, 0, 0]) lid(b);
        else if (part == "cap")
            let (b = get(L, "body")) rotate([0, 90, 0]) translate([-get(b, "x")[1] - get(b, "end_t"), 0, 0]) cap(b);
        // the front end of the frame only, the snap ring on a stub of plate: a quick print to test the snap on a syringe
        else if (part == "ring_test")
            let (f = get(L, "frame")) intersection() {
                frame(f);
                translate([get(f, "ring_x") - 1, -100, -1]) cube([get(f, "ring")[1] + 6, 200, 200]);
            }
        else if (part == "front_plate")
            front_plate(get(L, "body"), get(get(L, "syringe"), "barrel_od"));
        else if (part == "cradle")
            rotate([180, 0, 0]) cradle(get(L, "cradle"));
        else if (part == "report")
            report(L);
        else
            assert(false, str("no part '", part, "'"));
    }

// ---- Layout

// The layout for a syringe and motor, by Customizer name, with the print settings above.
// motor "auto": the default motor for the syringe in syringes.scad.
// For an adapter in another project: `use <cad/main.scad>`, then front_x(), tip_x(), and the body's
// front_face() and mount_front.
function actuator(syringe, motor = "auto") =
    let (
        chosen = syringe_by_name(syringe),
        own = motor == "auto" || motor == syringe_motor(syringe),
        driven = motor_by_name(own ? syringe_motor(syringe) : motor)
    )
    assert(!is_undef(chosen), str("no syringe '", syringe, "'"))
    assert(
        !is_undef(driven),
        str("no motor '", motor, "'")
    )
    layout(
        syringe=chosen, motor=driven, pin=m3_shcs, pin_washer=m3_washer, fit=fit, press=press,
        hole=hole, wall=wall, grip=grip, ring_grip=ring_grip, family=own ? body_family(syringe) : []
    );

// The x of the outer face of the front wall, which an adapter mounts against.
function front_x(L) = let (b = get(L, "body")) get(b, "x")[0] - get(b, "end_t");

// The x of the front end of the syringe: the nozzle tip, or the luer-lock collar if that extends further.
function tip_x(L) = let (s = get(L, "syringe")) -get(s, "flange_t") - get(s, "barrel_l") - get(s, "nozzle_l");

// plate_t: stiff enough over the frame length.
// pocket: depth of the gearbox into the plate, which locates it square.
// gap: crank underside above the plate, set by the shaft tip bottoming in the blind crank bore.
// float: clip underside above the plate.
// clip_wall: the clip cup wall; it carries only the stroke load on the push-button rim.
// rod_min: shortest rod, unless the row has crank_as. At least 3 throws, so the rod angle is at most
// asin(1/3) = 19.5 degrees.
// rod_w: 2 of wall around a boss bore. boss_d: the washer overlaps the rod bore by at least 0.5 per side.
// play: axial float of the rod end between its seat and the washer.
// sled: [extension past the clip pin, depth of the sled top and the rail tops below the rod].
// slide: per side, clearance of the sled between the rails.
// recess: depth of the motor screw heads below the plate top; the motor row gives its screws and counterbore.
// margin: the stopper stops this short of each end of travel, for error in exposed, stroke and print.
// friction: seal friction, N, assumed, for the torque estimate in the report.
// pin_l: pin screw length. window: the body window is wider than the flanges by this, room for fingers.
// family: the rows that share this syringe's body, including itself; [] for a separate body.
// fix: [axis_z, frame width] set by a family; mech_only: skip the body. Both for recursive calls to layout().
function layout(
    syringe,
    motor,
    pin,
    pin_washer,
    fit,
    press,
    hole,
    wall,
    grip,
    ring_grip,
    plate_t = 5,
    pocket = 2,
    gap = 1,
    float = 1.5,
    clip_wall = 2,
    rod_t = 4,
    rod_min = 90,
    rod_w = 10,
    boss_d = 5.6,
    play = 0.3,
    sled = [20, 2],
    slide = 0.3,
    recess = 0.2,
    margin = 1,
    pin_l = 10,
    window = 3.5,
    friction = 3,
    family = [],
    fix = undef,
    mech_only = false,
    cradle_screw_l = 8
) =
    let (
        throw = get(syringe, "stroke") / 2 - margin,
        boss = [boss_d, rod_t + play],
        rod_bore = boss_d + 2 * fit,
        tap = get(pin, "tap") + 2 * hole,
        clip = clip_spec(syringe, tap, fit, clip_wall, boss, rod_w, sled, grip),
        button_in = get(syringe, "exposed") + margin,
        // a family fixes the axis height and plate width to the largest in the family, so one body fits all
        fixed = !is_undef(fix) ? fix
        : family == [] ? undef
        : [
            max(
                [
                    for (r = family) axis_height(
                        plate_t, float, clip_spec(
                            r, tap, fit, clip_wall, boss, rod_w,
                            sled, grip
                        )
                    ),
                ]
            ),
            max([for (r = family) plate_w(r, fit)]),
        ],
        // crank_as: the layout of another syringe whose crank position this one keeps, by adjusting the rod length
        like = has(syringe, "crank_as") ? layout(
                get(syringe, "crank_as"), motor, pin, pin_washer, fit, press, hole, wall, grip, ring_grip,
                plate_t, pocket, gap, float, clip_wall, rod_t, rod_min, rod_w, boss_d, play, sled, slide,
                recess, margin, pin_l, window, friction, [], fixed, true
            )
        : undef,
        // the frame and the clip depend only on these, so a crank_as syringe that matches them reuses both
        differ = is_undef(like) ? []
        : [
            for (f = ["barrel_od", "flange", "flange_t", "button_d", "button_t", "plunger_span"]) if (get(get(like, "syringe"), f) != get(syringe, f)) f,
        ],
        rod_l = is_undef(like) ? max(rod_min, ceil(3 * throw))
        : get(like, "crank_x") - button_in - get(clip, "pin_x") - throw,
        axis_z = is_undef(fixed) ? axis_height(plate_t, float, clip) : fixed[0],
        hub_z = plate_t + gap,
        bore = pocket + get(motor, "shaft_l") - hub_z,
        crank = crank_spec(motor, tap, press, throw, axis_z - hub_z, boss, bore, rod_w, m3_shcs, m3_nut, fit),
        rod = rod_spec(rod_bore, rod_l, rod_t, rod_w),
        crank_x = button_in + get(clip, "pin_x") + rod_l + throw,
        rails = [button_in + 2 * throw + get(clip, "sled_end") + 1, get(clip, "half_w") + slide, axis_z - sled[1]],
        sweep_x = crank_x - throw - rod_w / 2,
        stack = boss[1] + get(pin_washer, "h"),
        pin_tip = axis_z + stack - pin_l,
        mount = get(motor, "mount"),
        motor_screw = mount[0],
        motor_screw_l = mount[1],
        motor_bore = mount[2],
        motor_seat_z = plate_t - motor_bore[1] - recess,
        flat_head = get(motor_screw, "head") == "flat",
        // a flat head seats where its cone meets the clearance hole; other heads sit on the counterbore floor
        motor_head_z = flat_head ? motor_seat_z + (get(motor_screw, "head_d") - get(motor_screw, "clear") - 2 * fit) / 2
        : motor_seat_z,
        // a flat head screw length is overall; other screw lengths are under the head
        motor_thread = pocket - (motor_head_z - motor_screw_l),
        cradle = cradle_spec(motor, pocket, pin, m3_set, m3_nut, fit),
        own_frame = frame_spec(
            syringe, motor, motor_screw, fit, wall, plate_t, pocket, axis_z, crank_x, rails,
            motor_seat_z, motor_bore[0], ring_grip, w=is_undef(fixed) ? undef : fixed[1],
            cradle=cradle, tap=tap
        ),
        // the mechanism of each member, for the shared body; measured from the crank, which is in the same place in each
        members = family == [] || mech_only ? []
        : [
            for (r = family) layout(
                r, motor, pin, pin_washer, fit, press, hole, wall, grip, ring_grip, plate_t,
                pocket, gap, float, clip_wall, rod_t, rod_min, rod_w, boss_d, play, sled,
                slide, recess, margin, pin_l, window, friction, [], fixed, true
            ),
        ],
        shift = [for (m = members) crank_x - get(m, "crank_x")],
        frame = members == [] ? own_frame
        : frame_spec(
            syringe, motor, motor_screw, fit, wall, plate_t, pocket, axis_z, crank_x, rails,
            motor_seat_z, motor_bore[0], ring_grip, w=fixed[1], cradle=cradle, tap=tap,
            front=min(
                [
                    for (i = [0:len(members) - 1]) get(get(members[i], "frame"), "x")[0] + shift[i],
                ]
            )
        ),
        // front mounting holes, horizontal spacing: the narrowest multiple of 10 at which the heads clear the snap
        // ring by 0.5; a shared body uses the widest in its group
        ring_half = (get(syringe, "barrel_od") + 2 * fit) / 2 + get(frame, "ring")[2],
        mount_w = 10 * ceil(2 * (ring_half + get(pin, "head_d") / 2 + 0.5) / 10),
        // extreme [y, z] points of the frame and its contents over a turn, for the body to clear
        reach = throw + rod_w / 2,
        motor_z = pocket - get(motor, "gearbox_l") - get(motor, "can_l") - get(motor, "tail_l"),
        envelope = [
            [reach, hub_z],
            [reach, axis_z + rod_t],
            [throw + get(pin_washer, "od") / 2, axis_z + stack + get(pin, "head_h")],
            [motor_half_w(motor), motor_z],
            [get(cradle, "half_y"), -get(cradle, "depth")],
            [get(frame, "w") / 2 + get(frame, "dovetail"), 0],
            [get(syringe, "flange")[0] / 2, axis_z + get(syringe, "flange")[1] / 2],
            [get(clip, "half_w"), axis_z + get(clip, "top")],
        ],
        // the same, for the part in front of the rod swing; the rod is checked against it separately
        front = [
            [get(frame, "w") / 2 + get(frame, "dovetail"), 0],
            [get(syringe, "flange")[0] / 2, axis_z + get(syringe, "flange")[1] / 2],
            [get(clip, "half_w"), axis_z + get(clip, "top")],
            [get(pin_washer, "od") / 2, axis_z + stack + get(pin, "head_h")],
        ],
        // what the body needs for this syringe: [envelope, front, sweep_x, back x, window, barrel_od, mount_w,
        // crank_x, throw, rod_l]
        needs = [
            envelope,
            front,
            crank_x - reach,
            max(crank_x + reach, get(frame, "x")[1]) + 2,
            [button_in + 2 * throw + get(clip, "back") + 5, get(syringe, "flange")[0] + window],
            get(syringe, "barrel_od"),
            mount_w,
            crank_x,
            throw,
            rod_l,
        ],
        all = members == [] ? [needs] : [for (m = members) get(m, "needs")],
        sh = members == [] ? [0] : shift,
        n = len(all),
        // only the body uses the rod edges, so a member laid out only for its needs skips them
        rod_edges = mech_only ? []
        : [
            for (x = [get(frame, "x")[0]:1:crank_x]) [x, max([for (i = [0:n - 1]) rod_edge(x - sh[i], all[i][7], all[i][8], all[i][9], rod_w / 2)])],
        ],
        front_all = [for (a = all) each a[1]],
        body = mech_only ? undef
        : body_spec(
            front_all, concat([for (a = all) each a[0]], front_all), rod_edges,
            min([for (i = [0:n - 1]) all[i][2] + sh[i]]),
            [get(frame, "x")[0], max([for (i = [0:n - 1]) all[i][3] + sh[i]])],
            [max([for (i = [0:n - 1]) all[i][4][0] + sh[i]]), max([for (a = all) a[4][1]])], axis_z,
            max([for (a = all) a[5]]), [get(frame, "w"), get(frame, "dovetail"), plate_t],
            get(frame, "x")[1], pin, tap, motor_z + 5, fit,
            mount_front=[max([for (a = all) a[6]]), 10, 15]
        )
    ) assert(bore >= 5, str("the shaft reaches only ", bore, " into the crank"))
    assert(
        rod_l >= ceil(3 * throw), str(
            "the rod is ", rod_l, ", under three throws, to keep the crank of ",
            is_undef(like) ? "" : get(get(like, "syringe"), "name")
        )
    )
    assert(
        differ == [], str(
            "crank_as names ", is_undef(like) ? "" : get(get(like, "syringe"), "name"),
            ", which differs in ", differ
        )
    )
    assert(axis_z - hub_z - bore >= 1.5, "the crank's blind bore leaves under 1.5 over the shaft's tip")
    assert(pin_tip >= hub_z, str("the pin screws reach ", hub_z - pin_tip, " too low: they would drag on the plate"))
    assert(pin_l - stack >= 4, "the pin screws have under 4 of thread")
    assert(get(pin_washer, "od") - rod_bore >= 1, "the washers barely overlap the rod's bores")
    assert(rod_w - rod_bore >= 4, "the rod has under 2 of wall round its bores")
    assert(get(syringe, "barrel_l") > margin + 2 * throw, "the stroke pulls the stopper's face out of the barrel")
    assert(sweep_x - rails[0] >= 1, str("the rails reach ", rails[0] - sweep_x + 1, " into the crank's sweep"))
    assert(sled[1] >= 1, "the sled and the rails are under 1 below the rod")
    assert(get(frame, "w") - motor_size(motor)[1] - 2 * fit >= 3, "the plate is too narrow round the motor's gearbox")
    assert(motor_seat_z - pocket >= 1, "the motor screws' counterbores leave under 1 over the gearbox's pocket")
    assert(
        get(cradle, "ear") + plate_t - 0.6 >= cradle_screw_l,
        "the cradle's screws are longer than its flange and the plate's threads"
    )
    assert(motor_thread >= 1.2, str("the motor screws reach only ", motor_thread, " into the gearbox"))
    assert(
        !has(motor, "hole_depth") || motor_thread <= get(motor, "hole_depth") - 0.5,
        str("the motor screws reach ", motor_thread, " into the gearbox's holes, too near their bottoms")
    )
    [
        ["name", "layout"],
        ["syringe", syringe],
        ["motor", motor],
        ["pin", pin],
        ["pin_l", pin_l],
        ["pin_washer", pin_washer],
        ["motor_screw", motor_screw],
        ["motor_screw_l", motor_screw_l],
        ["motor_seat_z", motor_seat_z],
        ["motor_head_z", motor_head_z],
        ["motor_thread", motor_thread],
        ["friction", friction],
        ["pin_thread", pin_l - stack],
        ["throw", throw],
        ["rod_l", rod_l],
        ["axis_z", axis_z],
        ["pocket", pocket],
        ["hub_z", hub_z],
        ["crank_x", crank_x],
        ["frame", frame],
        ["crank", crank],
        ["rod", rod],
        ["clip", clip],
        ["body", body],
        ["needs", needs],
        ["cradle", cradle],
        ["cradle_screw_l", cradle_screw_l],
    ];

// Height of the syringe axis above the underside of the plate, for a clip.
function axis_height(plate_t, float, clip) = plate_t + float + get(clip, "half_w");

// The rod edge at x, at its widest over a turn: how far the rod swings off the axis there, plus half its width.
function rod_edge(
    x,
    crank_x,
    throw,
    rod_l,
    half_w
) =
    half_w + max(
        [
            for (a = [0:2:358]) let (
                p = [crank_x + throw * cos(a), throw * sin(a)],
                c = p[0] - sqrt(rod_l * rod_l - p[1] * p[1])
            ) x >= c && x <= p[0] ? abs(p[1]) * (x - c) / (p[0] - c)
            : 0,
        ]
    );

// [x, y] of the crank pin at crank angle a.
function crank_pin(L, a) = [get(L, "crank_x"), 0] + get(L, "throw") * [cos(a), sin(a)];

// x of the clip pin at crank angle a; it stays on the axis.
function clip_pin_x(L, a) = crank_pin(L, a)[0] - sqrt(pow(get(L, "rod_l"), 2) - pow(crank_pin(L, a)[1], 2));

// ---- Assembly and report

module assembly(L, a, bought = true, body = false) {
    z = get(L, "axis_z");
    cp = crank_pin(L, a);
    px = clip_pin_x(L, a);
    button_x = px - get(get(L, "clip"), "pin_x");
    color("wheat") frame(get(L, "frame"));
    color("tan") translate([get(L, "crank_x"), 0, 0]) cradle(get(L, "cradle"));
    color("gold") translate([get(L, "crank_x"), 0, get(L, "hub_z")]) rotate([0, 0, a]) crank(get(L, "crank"));
    color("mediumseagreen") translate([px, 0, z]) rotate([0, 0, atan2(cp[1], cp[0] - px)]) rod(get(L, "rod"));
    color("royalblue") translate([button_x, 0, z]) clip(get(L, "clip"));
    if (body)
        color("lightsteelblue", 0.35) {
            body(get(L, "body"));
            lid(get(L, "body"));
            cap(get(L, "body"));
        }
    if (body && bought)
        mount_screws(L);
    if (bought) {
        translate([0, 0, z]) syringe(get(L, "syringe"), button_x);
        translate([get(L, "crank_x"), 0, get(L, "pocket")]) motor(get(L, "motor"));
        screws(L, [cp, [px, 0]]);
    }
}

// Pin screws and washers on their bosses at pins [[x, y], ...]; motor screws in their counterbores.
// Pin screw length is measured under the head.
module screws(L, pins) {
    pin = get(L, "pin");
    washer = get(L, "pin_washer");
    ms = get(L, "motor_screw");
    seat = get(L, "axis_z") + get(get(L, "crank"), "boss")[1];
    color("silver")for (p = pins)
        translate([p[0], p[1], seat]) {
            washer(washer);
            screw(pin, get(L, "pin_l"), get(washer, "h"));
        }
    color("dimgray")for (dx = [-1, 1] * get(get(L, "motor"), "hole_pitch") / 2)
        translate([get(L, "crank_x") + dx, 0, get(L, "motor_head_z")]) if (get(ms, "head") == "flat")
            flat_screw(ms, get(L, "motor_screw_l"));
        else
            screw(ms, get(L, "motor_screw_l"), 0);
}

// M3 socket-head screws through the knocked-out mounting holes, heads inside, shown 6 past the body.
// Fit the front screws first. The top screws can also go in first if the frame slides in with the
// crank along the axis; with the crank turned across, its pin screws hit them.
module mount_screws(L) {
    b = get(L, "body");
    sc = get(b, "screw");
    x = get(b, "x");
    color("silver") {
        for (h = get(b, "mount_front"))
            translate([x[0], h[0], h[1]]) rotate([0, 90, 0]) screw(sc, get(b, "end_t") + 6, 0);
        for (h = get(b, "mount_top"))
            translate([h[0], h[1], get(b, "T")]) rotate([180, 0, 0])
                    screw(sc, get(b, "wall") + get(b, "lid")[0] + 6, 0);
    }
}

// Echoes the parts to buy and the derived dimensions.
module report(L) {
    f = get(L, "frame");
    throw = get(L, "throw");
    m = get(L, "motor");
    sy = get(L, "syringe");
    echo(str("motor ", get(m, "name")));
    // peak crank torque is about the plunger force times the throw; in kg.cm, the unit gearmotors are rated in
    kgcm = throw / 1000 / 0.0980665;
    area = PI * pow(get(sy, "bore_d"), 2) / 4;
    echo(
        str(
            "torque at the crank, estimated: ", get(L, "friction") * kgcm, " kg.cm on an open line (",
            get(L, "friction"), " N of seal friction, assumed), and ", 0.1 * area * kgcm,
            " more per bar of vacuum or back-pressure; keep it under ", get(m, "torque"), " kg.cm for this motor"
        )
    );
    echo(
        str(
            "stroke ", 2 * throw, ", crank throw ", throw, ", rod ", get(L, "rod_l"), ", peak rod angle ",
            asin(throw / get(L, "rod_l")), " deg"
        )
    );
    echo(
        str(
            "frame ", get(f, "x")[1] - get(f, "x")[0], " x ", get(f, "w"), ", syringe axis ", get(L, "axis_z"),
            " above its underside"
        )
    );
    b = get(L, "body");
    echo(
        str(
            "body ", get(b, "x")[1] - get(b, "x")[0] + 2 * get(b, "end_t"), " long; ",
            [
                for (
                    sec = [
                        get(b, "front"),
                        get(b, "back"),
                    ]
                ) [2 * (sec[0] + get(b, "wall")), get(b, "T") + get(b, "lid")[0] - sec[1] + 2 * get(b, "wall")],
            ],
            " wide x high at the front and the back, outside, with the lid"
        )
    );
    echo(
        str(
            "screws: 2 x M3 x ", get(L, "pin_l"), " with 2 x M3 washer (crank pin, clip pin), ", get(L, "pin_thread"),
            " of thread; 2 x ", get(get(L, "motor_screw"), "name"), " x ", get(L, "motor_screw_l"), " (motor), ",
            get(L, "motor_thread"), " of it into the gearbox; 2 x M3 x 10 (cap); 1 x M3 x ",
            get(get(L, "crank"), "set_l"), " socket head and 1 x M3 square nut (crank)"
        )
    );
    c = get(L, "cradle");
    echo(
        str(
            "cradle: 2 x M3 x ", get(L, "cradle_screw_l"), " (into the plate from below); 2 x M3 x ", get(c, "set_l"),
            " ", get(get(c, "set"), "name"), " and 2 x M3 square nut",
            " (against the gearbox, if the motor can move in the cradle); blue threadlocker on every motor and",
            " cradle screw"
        )
    );
    echo(
        "front plate, optional: 4 x M3 x 10 from inside the body through its front knockouts, and 4 x M3 square nuts on the plate"
    );
    mf = get(b, "mount_front");
    mt = get(b, "mount_top");
    echo(
        str(
            "mounting, knockouts for M3: 4 in the front, ", mf[3][0] - mf[0][0], " across x ", mf[3][1] - mf[0][1],
            " up, centred ", (mf[0][1] + mf[3][1]) / 2, " over the plate's underside, where the syringe's axis is ",
            get(L, "axis_z"), "; 4 in the roof's shoulders, ", mt[3][1] - mt[0][1], " across x ", mt[3][0] - mt[0][0],
            " along, centred ", get(b, "x")[1] - (mt[0][0] + mt[3][0]) / 2, " in front of the back end"
        )
    );
}
