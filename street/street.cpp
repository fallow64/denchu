// The street itself: two rows of houses with a road between them, utility poles, and a town behind it.
//
// Everything random comes from one generator with a fixed seed, so the street is always the same. That also means that the
// ORDER of the uniform() calls matters: adding one changes every house after it.
#include "street.h"

#include <algorithm>
#include <cmath>
#include <random>

std::vector<Vec> street_lamps;

using enum Material;

static std::mt19937 generator(1998);
static float uniform(float from = 0, float to = 1) { return from + (to - from) * (generator() / 4294967296.f); }
static bool chance(float probability) { return uniform() < probability; }

// ---------------------------------------------------------------- houses

// Which way a wall faces.
enum class Wall { Street, Camera };

// A sliding window. `at` is the wall's position, `from` and `to` run along the wall, `outward` is +1 or -1.
static void window(Wall wall, float at, float from, float to, float bottom, float top, int outward, float lit_probability) {
    auto panel = [&](float from, float to, float bottom, float top, float depth) {
        float inner = at, outer = at + outward * depth;
        if (inner > outer) std::swap(inner, outer);
        if (wall == Wall::Street) box({inner, bottom, from}, {outer, top, to});
        else box({from, bottom, inner}, {to, top, outer});
    };
    Pen before = pen;

    pen.use(Plain, .95);
    panel(from - .06, to + .06, bottom - .06, top + .06, .05);      // frame
    pen.use(chance(lit_probability) ? LitGlass : Glass, .55);
    float middle = (from + to) / 2;
    panel(from, middle - .02, bottom, top, .07);
    panel(middle + .02, to, bottom, top, .065);
    if (chance(.4)) {                                               // awning
        pen.use(Plain, .8);
        panel(from - .1, to + .1, top + .12, top + .17, .45);
    }

    pen.material = before.material;
    pen.tone = before.tone;
}

static void tv_antenna(Vec foot) {
    pen.use(Plain, .3);
    float height = uniform(1.6, 2.6);
    rod(foot, foot + Vec{0, height, 0}, .025);

    float angle = uniform(-.5, .5);
    Vec along = {cosf(angle), 0, sinf(angle)}, across = {-along.z, 0, along.x};
    Vec top = foot + Vec{0, height - .1f, 0};
    rod(top - along * .8, top + along * .8, .018);
    for (int i = 0; i < 8; i++) {
        float length = .42 - .03 * i;
        Vec at = top + along * (-.75 + i * .21);
        rod(at - across * length, at + across * length, .012);
    }
    if (chance(.6)) {                                               // a second, smaller one below, turned sideways
        top.y -= .45;
        rod(top - across * .5, top + across * .5, .018);
        for (int i = 0; i < 4; i++) {
            Vec at = top + across * (-.45 + i * .3);
            rod(at - along * .7, at + along * .7, .012);
        }
    }
}

// The footprint of a house. `street_x` is the wall that faces the road, `to_street` the direction from it to the road.
struct Plot {
    float x0, x1, z0, z1;
    float street_x;
    int to_street;
};

static void flat_roof(const Plot &p, float height) {
    pen.use(Plain, .8);
    box({p.x0 - .15f, height, p.z0 - .15f}, {p.x1 + .15f, height + .25f, p.z1 + .15f});

    pen.use(Plain, .6);                                             // railing
    float foot = height + .25f, top = height + 1.2f;
    for (float x = p.x0; x < p.x1; x += .8) rod({x, foot, p.z0}, {x, top, p.z0}, .02);
    for (float z = p.z0; z < p.z1; z += .8) rod({p.street_x, foot, z}, {p.street_x, top, z}, .02);
    rod({p.x0, top, p.z0}, {p.x1, top, p.z0}, .03);
    rod({p.street_x, top, p.z0}, {p.street_x, top, p.z1}, .03);

    if (chance(.8)) {                                               // water tank on four legs
        float x = (p.x0 + p.x1) / 2, z = (p.z0 + p.z1) / 2;
        pen.tone = .8;
        for (int leg = 0; leg < 4; leg++) {
            int right = leg & 1, far = leg & 2;
            rod({x + (right ? .6f : -.6f), height, z + (far ? .6f : -.6f)},
                {x + (right ? .5f : -.5f), height + 1.5f, z + (far ? .5f : -.5f)}, .04);
        }
        cylinder({x, height + 1.5f, z}, {x, height + 2.7f, z}, .7, .7, 16);
    }
}

// Two slopes that meet in a ridge. With `hip` above 0 the ends of the roof slope as well.
static void pitched_roof(const Plot &p, float height, float wall_tone, bool ridge_along_street, float hip) {
    float rise = uniform(1.5, 2.1);
    pen.object++;
    constexpr float overhang = .45, thickness = .16;
    float eaves = height - .12;
    float x0 = p.x0 - overhang, x1 = p.x1 + overhang, z0 = p.z0 - overhang, z1 = p.z1 + overhang;

    // u runs across the ridge and v along it, whichever way the house is turned
    auto point = [&](float u, float y, float v) -> Vec { return ridge_along_street ? Vec{u, y, v} : Vec{v, y, u}; };
    float u0 = ridge_along_street ? x0 : z0, u1 = ridge_along_street ? x1 : z1;
    float v0 = ridge_along_street ? z0 : x0, v1 = ridge_along_street ? z1 : x1;
    float ridge = (u0 + u1) / 2, ridge_y = eaves + rise;

    quad(point(u0, eaves, v0), point(u0, eaves, v1), point(ridge, ridge_y, v1 - hip), point(ridge, ridge_y, v0 + hip));
    pen.object++;
    quad(point(u1, eaves, v1), point(u1, eaves, v0), point(ridge, ridge_y, v0 + hip), point(ridge, ridge_y, v1 - hip));

    if (hip > 0) {
        pen.object++;
        triangle(point(u0, eaves, v0), point(ridge, ridge_y, v0 + hip), point(u1, eaves, v0));
        pen.object++;
        triangle(point(u0, eaves, v1), point(ridge, ridge_y, v1 - hip), point(u1, eaves, v1));
    } else {
        pen.use(Plain, wall_tone);                                  // the walls go on up to the ridge
        for (float v : {v0 + overhang, v1 - overhang}) {
            pen.object++;
            triangle(point(u0 + overhang, height, v), point(ridge, eaves + rise - .1, v), point(u1 - overhang, height, v));
        }
        pen.tone = .6;                                              // boards along the edge of the roof
        for (float v : {v0, v1}) {
            pen.object++;
            quad(point(u0, eaves - thickness, v), point(u0, eaves, v),
                 point(ridge, ridge_y, v), point(ridge, ridge_y - thickness, v));
            pen.object++;
            quad(point(u1, eaves - thickness, v), point(ridge, ridge_y - thickness, v),
                 point(ridge, ridge_y, v), point(u1, eaves, v));
        }
    }

    pen.use(Plain, .55);                                            // gutters
    pen.object++;
    float gutter = eaves - .05f;
    if (ridge_along_street) {
        rod({x0, gutter, z0}, {x0, gutter, z1}, .06);
        rod({x1, gutter, z0}, {x1, gutter, z1}, .06);
    } else {
        rod({x0, gutter, z0}, {x1, gutter, z0}, .06);
    }

    pen.tone = .45;                                                 // ridge tiles
    Vec ridge_start = point(ridge, eaves + rise + .04, v0 + hip), ridge_end = point(ridge, eaves + rise + .04, v1 - hip);
    rod(ridge_start, ridge_end, .09);
    if (chance(.8)) tv_antenna(ridge_start + (ridge_end - ridge_start) * uniform(.2, .8));
}

static void windows(const Plot &p, float lit_probability) {
    for (bool upstairs : {false, true}) {
        float bottom = upstairs ? 3.75 : .9, top = upstairs ? 4.95 : 2.15;

        float z = p.z0 + uniform(.6, 1.1);
        while (z + 1.5 < p.z1 - .3) {
            if (chance(.8)) window(Wall::Street, p.street_x, z, z + uniform(1.1, 1.6), bottom, top, p.to_street, lit_probability);
            z += uniform(2.1, 3);
        }
        float x = p.x0 + uniform(.6, 1.2);
        while (x + 1.4 < p.x1 - .3) {
            if (chance(.8)) window(Wall::Camera, p.z0, x, x + uniform(1, 1.5), bottom, top, -1, lit_probability);
            x += uniform(2, 3);
        }
    }
}

static void balcony(const Plot &p) {
    constexpr float length = 2.8;
    float z = uniform(p.z0 + .6, p.z1 - 3.2);
    float depth = 1.1 * p.to_street, wall = p.street_x, edge = wall + depth;

    pen.use(Plain, .85);
    box({std::min(wall, edge), 2.95, z}, {std::max(wall, edge), 3.1, z + length});
    pen.tone = .92;
    for (float at = z; at <= z + 2.8; at += .14) rod({edge, 3.1, at}, {edge, 4, at}, .018);
    rod({edge, 4, z}, {edge, 4, z + length}, .035);

    pen.tone = .5;                                                  // laundry
    float line = wall + depth * .7f;
    rod({line, 4.75, z}, {line, 4.75, z + length}, .02);
    for (float at = z + .2; at < z + 2.4; at += uniform(.4, .7)) {
        pen.tone = uniform(.6, 1);
        pen.object++;
        float near_hem = uniform(3.8, 4.1), far_hem = uniform(3.8, 4.1);
        quad({line, 4.73, at}, {line, 4.73, at + .38f},
             {line + .02f, far_hem, at + .36f}, {line + .03f, near_hem, at + .02f});
    }
}

static void air_conditioners(const Plot &p) {
    for (bool upstairs : {false, true}) {
        if (!chance(.7)) continue;
        pen.use(Plain, .9);
        float x = uniform(p.x0 + .3, p.x1 - 1.2), y = upstairs ? 3.0 : .1;
        box({x, y, p.z0 - .38f}, {x + .8f, y + .6f, p.z0 - .02f});
        pen.object++;
        pen.tone = .4;
        cylinder({x + .3f, y + .3f, p.z0 - .39f}, {x + .3f, y + .3f, p.z0 - .41f}, .22, .22, 16);
    }
}

// `side` is -1 for the left of the street and +1 for the right.
static void house(float x0, float x1, float z0, float z1, int side) {
    enum { GableToCamera = 1, Hipped = 2, Flat = 3 };
    Plot plot = {x0, x1, z0, z1, side < 0 ? x1 : x0, side < 0 ? 1 : -1};

    float height = uniform(5.2, 6.1);
    int kind = generator() % 4;
    float wall_tone = uniform(.84, .99);

    pen.use(chance(.45) ? Siding : Plain, wall_tone);
    box({x0, 0, z0}, {x1, height, z1});
    pen.use(Plain, .7);                                             // band between the floors
    box({x0 - .03f, 2.75, z0 - .03f}, {x1 + .03f, 2.9, z1 + .03f});

    pen.use(Roof, uniform(.5, .75));
    if (kind == Flat) flat_roof(plot, height);
    else pitched_roof(plot, height, wall_tone, kind != GableToCamera, kind == Hipped ? 1.6 : 0);

    windows(plot, .33);
    if (chance(.6)) balcony(plot);
    air_conditioners(plot);

    pen.tone = .6;                                                  // downpipe
    float pipe = plot.street_x + plot.to_street * .07f;
    rod({pipe, 0, z0 + .12f}, {pipe, height, z0 + .12f}, .045);
}

// ---------------------------------------------------------------- poles

constexpr float crossarm_spacing = .7;
constexpr float big_pole_x = 4.4, big_pole_z = 9.5, big_pole_height = 12;

static float crossarm_half_width(int arm) { return arm == 0 ? 1.15 : arm == 1 ? 1.0 : .8; }

Vec live_wire_end(int arm) {
    return {big_pole_x - crossarm_half_width(arm) + .08f, big_pole_height - .13f - crossarm_spacing * arm, big_pole_z};
}

static void insulator(Vec foot, float height = .22) {
    pen.use(Plain, .97);
    cylinder(foot, foot + Vec{0, height, 0}, .05, .04, 8);
    cylinder(foot + Vec{0, height * .35f, 0}, foot + Vec{0, height * .55f, 0}, .085, .085, 8);
}

static void crossarm(float x, float y, float z, float half_width) {
    pen.use(Plain, .7);
    box({x - half_width, y - .05f, z - .06f}, {x + half_width, y + .05f, z + .06f});
    pen.tone = .4;                                                  // braces
    rod({x, y - .5f, z - .1f}, {x - half_width * .6f, y - .02f, z - .07f}, .018);
    rod({x, y - .5f, z - .1f}, {x + half_width * .6f, y - .02f, z - .07f}, .018);
    for (float u : {-half_width + .08f, -half_width * .45f, half_width * .45f, half_width - .08f})
        insulator({x + u, y + .05f, z});
}

static void transformer(Vec foot, float x, float z, float pole_height, int index) {
    auto ring = [&](float from, float to, float radius) { cylinder(foot + Vec{0, from, 0}, foot + Vec{0, to, 0}, radius, radius, 20); };
    pen.use(Plain, .88);
    ring(0, 1.05, .31);
    pen.tone = .7;
    ring(1.05, 1.12, .34);
    ring(.08, .13, .33);
    ring(.86, .91, .33);
    insulator(foot + Vec{-.14f, 1.12f, 0}, .26);
    insulator(foot + Vec{.14f, 1.12f, 0}, .26);

    pen.use(Plain, .88);                                            // leads up to the crossarms
    wire(foot + Vec{-.14f, 1.4f, 0}, {x - .45f * (index - 1) - .2f, pole_height - 2.45f, z}, -.12, .9, 8);
    wire(foot + Vec{.14f, 1.4f, 0}, {x + .4f, pole_height - 1.75f, z}, -.18, .9, 8);
}

// The big pole is the one in front: four crossarms instead of three, and three transformers instead of at most one.
static void utility_pole(float x, float z, float height, int side, bool big) {
    pen.use(Concrete, .82);
    cylinder({x, 0, z}, {x, height, z}, .19, .13, 20);
    pen.use(Stripes, .9);
    cylinder({x, .5, z}, {x, 2, z}, .2, .195, 20, false);

    pen.use(Plain, .4);                                             // rungs, left and right in turn
    for (float y = 2.6; y < height - 1.6; y += .45) {
        float direction = (int(y / .45) & 1) ? 1 : -1;
        rod({x + direction * .14f, y, z}, {x + direction * .36f, y, z}, .014);
    }
    for (int arm = 0; arm < (big ? 4 : 3); arm++)
        crossarm(x, height - .4 - .7 * arm, z, crossarm_half_width(arm));

    if (big || chance(.6)) {
        float y = height - 4.6;
        for (int i = 0; i < (big ? 3 : 1); i++) {
            float angle = side < 0 ? 0 : M_PI;
            Vec beside = {x + .52f * cosf(angle), y, z + .52f * sinf(angle) * -1};
            Vec in_a_row = {x + (i - 1) * .72f, y, z - .5f};
            transformer(big ? in_a_row : beside, x, z, height, i);
        }
        pen.use(Plain, .6);                                         // the shelf they stand on
        box({x - 1.1f, y - .09f, z - .62f}, {x + 1.1f, y, z - .5f});
        box({x - 1.1f, y - .09f, z - .2f}, {x + 1.1f, y, z - .1f});
    }

    pen.use(Plain, .92);                                            // junction boxes
    box({x - .17f, 4.2, z - .38f}, {x + .17f, 5.0, z - .17f});
    box({x + .16f, 5.5, z - .14f}, {x + .42f, 6.1, z + .14f});
    pen.use(Red, .8);                                               // signs
    box({x - .13f, 2.5, z - .225f}, {x + .13f, 3.6, z - .2f});
    pen.use(Plain, .98);
    box({x - .12f, 3.68, z - .215f}, {x + .12f, 3.95, z - .19f});

    float lamp = x - side * 1.7f, lamp_end = lamp - side * .55f, hood_end = lamp - side * .6f;
    pen.use(Plain, .6);
    rod({x, 6.6, z}, {lamp, 7.0, z}, .035);
    pen.use(Lamp, 1);
    box({std::min(lamp, lamp_end), 6.93, z - .09f}, {std::max(lamp, lamp_end), 7.02, z + .09f});
    pen.use(Plain, .7);
    box({std::min(lamp, hood_end), 7.02, z - .12f}, {std::max(lamp, hood_end), 7.1, z + .12f});
}

static void poles_and_wires() {
    constexpr float right = big_pole_x, left = -3.95, height = 11.2;
    auto right_z = [](int i) { return big_pole_z + i * 19; };
    auto left_z = [](int i) { return 31.f + i * 24; };

    utility_pole(right, big_pole_z, big_pole_height, 1, true);
    for (int i = 1; i < 9; i++) utility_pole(right, 9.5 + i * 19, height, 1, false);
    for (int i = 0; i < 7; i++) utility_pole(left, 31 + i * 24, 10.6, -1, false);
    for (int i = 0; i < 9; i++) street_lamps.push_back({right - 1.95f, 6.9f, right_z(i)});
    for (int i = 0; i < 7; i++) street_lamps.push_back({left + 1.95f, 6.9f, left_z(i)});

    pen.use(Plain, .1);
    for (int i = 0; i < 8; i++) {                                   // along the right side
        float a = right_z(i), b = a + 19;
        float height_a = i ? height : big_pole_height;
        for (int arm = 0; arm < 3; arm++) {
            float half = crossarm_half_width(arm);
            for (float u : {-half + .08f, -half * .45f, half * .45f, half - .08f})
                wire({right + u, height_a - .13f - .7f * arm, a}, {right + u, height - .13f - .7f * arm, b}, .35 + .1 * uniform(), .75);
        }
        wire({4.55, 5.9, a}, {4.55, 5.8, b}, .4, 2.4);
        wire({4.55, 5.6, a}, {4.5, 5.6, b}, .5, 1.4);
        wire({4.4, 5.3, a}, {4.45, 5.35, b}, .45, 1.8);
    }
    for (int i = 0; i < 6; i++) {                                   // along the left side
        float a = left_z(i), b = a + 24;
        for (int arm = 0; arm < 2; arm++)
            for (float u : {-1.f, -.5f, .5f, 1.f})
                wire({left + u, 10.2f - .7f * arm, a}, {left + u, 10.2f - .7f * arm, b}, .4, .75);
        wire({-3.95, 5.8, a}, {-3.95, 5.8, b}, .4, 1.8);
    }

    // from the big pole out of the right edge of the picture
    for (int arm = 0; arm < 3; arm++) wire({5.3, 11.86f - .7f * arm, 9.5}, {16, 12.4f - .7f * arm, 7.2}, .55, 1.2);
    wire({4.55, 5.8, 9.5}, {14, 6.6, 7}, .5, 2.6);
    wire({4.55, 5.5, 9.5}, {14, 6.2, 7}, .55, 1.6);

    // to the houses
    for (int i = 0; i < 16; i++) {
        float z = right_z(i % 8);
        Vec at_house;
        at_house.x = generator() & 1 ? 6.3f : -6.f;
        at_house.y = uniform(5, 5.8);
        at_house.z = z + uniform(2, 9);
        wire({4.4, uniform(6.2, 8.4), z}, at_house, .35, .7);
    }

    // across the street
    wire({4.4, 9.3, 28.5}, {-3.95, 9, 31}, .5, .8);
    wire({4.4, 8.8, 28.5}, {-3.95, 8.5, 31}, .6, .8);
    wire({4.4, 9, 66.5}, {-3.95, 9, 79}, .5, .8);

    // The desktop draws its four live wires itself, but their shadows still belong on the houses.
    pen.shadow_only = true;
    for (int k = 0; k < 4; k++) wire({-6.6, 9.6f - .45f * k, 6}, {4.1, 11.7f - .7f * k, 9.5}, .7, 1.6);
    pen.shadow_only = false;
}

// ---------------------------------------------------------------- the ground, and what stands beside the road

static void ground() {
    pen.use(Ground, .97);
    pen.object++;
    quad({-400, -.02, 1}, {-400, -.02, 900}, {400, -.02, 900}, {400, -.02, 1});
    pen.use(Road, .9);
    box({-3.1, -.1, 1}, {3.1, 0, 260});
    pen.use(Plain, .85);                                            // kerbs
    box({-3.45, -.1, 1}, {-3.1, .14, 260});
    box({3.1, -.1, 1}, {3.45, .14, 260});
    pen.use(Ground, .95);                                           // pavement
    box({3.45, -.1, 1}, {5, .12, 260});
}

static void houses() {
    float z = 9;                                                    // left of the street
    while (z < 170) {
        float length = uniform(7.5, 10.5);
        float setback = uniform(0, .6), depth = uniform(7, 9);
        house(-5.4 - depth, -5.4 - setback, z, z + length - 1.6, -1);
        z += length;
        if (chance(.12)) z += 5;
    }
    z = 12.5;                                                       // right
    while (z < 170) {
        float length = uniform(7.5, 10.5);
        float depth = uniform(7, 9), setback = uniform(0, .6);
        house(5.9 + setback, 6.4 + depth, z, z + length - 1.6, 1);
        z += length;
    }
    for (int side : {-1, 1}) {                                      // four more rows behind each
        for (int row = 1; row < 5; row++) {
            z = 16 + uniform(0, 6);
            while (z < 200) {
                float length = uniform(8, 13);
                float x = side * (16.5 + (row - 1) * 12.5) + uniform(-1, 1);
                house(side < 0 ? x - 8 : x, side < 0 ? x : x + 8, z, z + length - 2, side);
                z += length;
            }
        }
    }
}

static void garden_walls_and_shrubs() {
    for (int side : {-1, 1}) {
        float z = side < 0 ? 6 : 12;
        while (z < 150) {
            float length = uniform(5, 9);
            float x = side < 0 ? -4.5 : 5.0;
            pen.use(Blocks, .88);
            float height = uniform(1.2, 1.75), gap = uniform(.05, 1.3f);
            box({x - .08f, 0, z}, {x + .08f, height, z + length - gap});
            z += length;
        }
    }
    pen.material = Plain;
    for (int i = 0; i < 70; i++) {
        int side = generator() & 1 ? 1 : -1;
        float x = side < 0 ? -5.0 : 5.45, z = uniform(12, 110);
        pen.tone = .35;
        for (int lump = 0; lump < 5; lump++) {
            Vec center = {x + uniform(-.25, .25), uniform(1.1, 2.1), z + uniform(-.6, .6)};
            float radius = uniform(.3, .55);
            Vec half = {0, radius * .7f, 0};
            cylinder(center - half, center, radius * .6, radius, 9);
            cylinder(center, center + half, radius, radius * .45, 9);
        }
    }
}

static void street_furniture() {
    pen.use(Plain, .95);                                            // two vending machines
    box({4.62, .12, 16.2}, {5.3, 2.0, 17.3});
    pen.use(Red, .9);
    box({4.62, .12, 17.35}, {5.3, 2.0, 18.4});
    pen.use(VendingFront, .9);
    box({4.58, .95, 16.28}, {4.63, 1.85, 17.22});
    box({4.58, .95, 17.43}, {4.63, 1.85, 18.32});
    box({4.64, .98, 16.17}, {5.28, 1.85, 16.21});

    pen.use(Red, .8);                                               // traffic mirror
    rod({-3.3, 0, 24}, {-3.3, 3.1, 24}, .045);
    cylinder({-3.3, 3.3, 24.05}, {-3.3, 3.3, 23.95}, .42, .42, 24);
    pen.use(Plain, 1);
    cylinder({-3.3, 3.3, 23.94}, {-3.3, 3.3, 23.9}, .35, .35, 24);

    pen.material = Red;                                             // stop sign
    pen.object++;
    Vec sign = {3.45, 2.7, 13};
    triangle(sign + Vec{-.42, .25, 0}, sign + Vec{.42, .25, 0}, sign + Vec{0, -.45, 0});
    pen.use(Plain, .9);
    rod({3.45, .1, 13.04}, {3.45, 3.05, 13.04}, .035);

    pen.tone = .93;                                                 // guard rail
    for (float z = 20; z < 33; z += 2) rod({3.3, 0, z}, {3.3, .85, z}, .05);
    rod({3.3, .85, 20}, {3.3, .85, 32}, .045);
    rod({3.3, .5, 20}, {3.3, .5, 32}, .03);
}

// ---------------------------------------------------------------- the distance

static void apartment_blocks() {
    pen.material = Siding;
    for (int i = 0; i < 16; i++) {
        float x = uniform(-190, 190), z = uniform(190, 300), width = uniform(9, 34), height = uniform(13, 34);
        pen.tone = uniform(.75, .95);
        if (fabsf(x) < 8) x += 20;                                  // keep the end of the street open
        box({x - width / 2, 0, z}, {x + width / 2, height, z + 10});

        pen.use(Glass, .5);
        for (float y = 2; y < height - 2; y += 3)
            for (float at = x - width / 2 + 1; at < x + width / 2 - 1.6; at += 2.6)
                box({at, y, z - .2f}, {at + 1.5f, y + 1.4f, z});
        pen.material = Siding;
    }
}

constexpr float pylon_height = 52;
static float pylon_arm_y(int arm) { return pylon_height * (.62 + .15 * arm); }
static float pylon_arm_length(int arm) { return arm == 1 ? 7.5 : 6; }

static void pylon(float x, float z) {
    pen.use(Plain, .55);
    constexpr int sections = 9;
    auto half_width = [](float t) { return (1 - t) * (1 - t) * 4.2f + .7f; };
    auto thickness = [&](float pixels) { return pixels_at(z, pixels); };

    for (int i = 0; i < sections; i++) {
        float t0 = i / (float)sections, t1 = (i + 1) / (float)sections;
        float w0 = half_width(t0), w1 = half_width(t1), y0 = t0 * pylon_height, y1 = t1 * pylon_height;
        // the four legs, going around; each side gets a cross and a horizontal bar
        constexpr int around[4][2] = {{-1, -1}, {1, -1}, {1, 1}, {-1, 1}};
        for (int leg = 0; leg < 4; leg++) {
            auto [ax, az] = around[leg];
            auto [bx, bz] = around[(leg + 1) % 4];
            Vec a0 = {x + ax * w0, y0, z + az * w0}, a1 = {x + ax * w1, y1, z + az * w1};
            Vec b0 = {x + bx * w0, y0, z + bz * w0}, b1 = {x + bx * w1, y1, z + bz * w1};
            rod(a0, a1, thickness(.9));
            rod(a0, b1, thickness(.45));
            rod(b0, a1, thickness(.45));
            rod(a1, b1, thickness(.45));
        }
    }
    for (int arm = 0; arm < 3; arm++) {
        float y = pylon_arm_y(arm), length = pylon_arm_length(arm);
        for (int side : {-1, 1}) {
            Vec tip = {x + side * length, y, z};
            rod({x, y + 1.2f, z}, tip, thickness(.8));
            rod({x, y - .2f, z}, tip, thickness(.8));
            for (int j = 1; j < 4; j++)
                rod({x + side * length * j / 4, y - .1f, z},
                    {x + side * length * (j - .5f) / 4, y + 1.2f - 1.2f * (j - .5f) / 4, z}, thickness(.4));
            rod(tip, {x + side * length, y - 1.6f, z}, thickness(.8));
        }
    }
}

static void power_line() {
    pylon(-46, 175);
    pylon(34, 235);
    pylon(98, 300);
    pylon(-150, 120);

    pen.use(Plain, .2);
    const Vec feet[] = {{-150, 0, 120}, {-46, 0, 175}, {34, 0, 235}, {98, 0, 300}};
    for (int span = 0; span < 4; span++) {
        for (int arm = 0; arm < 3; arm++) {
            for (int side : {-1, 1}) {
                float y = 52 * (.62 + .15 * arm) - 1.6, x = side * pylon_arm_length(arm);
                bool last = span == 3;                              // on to a pylon outside the picture
                Vec end = last ? Vec{190.f + x, y, 360} : feet[span + 1] + Vec{x, y, 0};
                wire(feet[span] + Vec{x, y, 0}, end, 4, last ? .5 : .55, 30);
            }
        }
    }
}

void build_street() {
    ground();
    houses();
    garden_walls_and_shrubs();
    poles_and_wires();
    street_furniture();
    apartment_blocks();
    power_line();
}
