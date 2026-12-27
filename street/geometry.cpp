#include "geometry.h"

#include <algorithm>
#include <cmath>

std::vector<Triangle> triangles;
Pen pen;

float dot(Vec a, Vec b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
Vec cross(Vec a, Vec b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }
Vec normalize(Vec a) { return a * (1 / sqrtf(dot(a, a))); }

float pixels_at(float z, float pixels) { return std::max(.0f, z * pixels / (camera::focal * 3840)); }

void triangle(Vec a, Vec b, Vec c) {
    Vec normal = normalize(cross(b - a, c - a));
    triangles.push_back({a, b - a, c - a, normal, pen.object, pen.material, pen.tone, pen.smooth, pen.shadow_only});
}

void quad(Vec a, Vec b, Vec c, Vec d) {
    triangle(a, b, c);
    triangle(a, c, d);
}

void box(Vec low, Vec high) {
    pen.object++;
    Vec p[8];   // bit 0 of the index = right, bit 1 = up, bit 2 = far
    for (int i = 0; i < 8; i++) p[i] = {i & 1 ? high.x : low.x, i & 2 ? high.y : low.y, i & 4 ? high.z : low.z};
    quad(p[0], p[2], p[3], p[1]);   // near
    quad(p[4], p[5], p[7], p[6]);   // far
    quad(p[0], p[4], p[6], p[2]);   // left
    quad(p[1], p[3], p[7], p[5]);   // right
    quad(p[2], p[6], p[7], p[3]);   // top
    quad(p[0], p[1], p[5], p[4]);   // bottom
}

void cylinder(Vec from, Vec to, float radius_from, float radius_to, int sides, bool caps) {
    pen.object++;
    Vec axis = normalize(to - from);
    Vec not_parallel = fabsf(axis.y) < .9 ? Vec{0, 1, 0} : Vec{1, 0, 0};
    Vec u = normalize(cross(axis, not_parallel)), v = cross(axis, u);
    bool smooth_before = pen.smooth;

    for (int i = 0; i < sides; i++) {
        float angle0 = i * 2 * M_PI / sides, angle1 = (i + 1) * 2 * M_PI / sides;
        Vec out0 = u * cosf(angle0) + v * sinf(angle0);
        Vec out1 = u * cosf(angle1) + v * sinf(angle1);

        pen.smooth = true;
        quad(from + out0 * radius_from, from + out1 * radius_from, to + out1 * radius_to, to + out0 * radius_to);
        pen.smooth = smooth_before;
        if (caps) {
            triangle(to, to + out0 * radius_to, to + out1 * radius_to);
            triangle(from, from + out1 * radius_from, from + out0 * radius_from);
        }
    }
}

void rod(Vec from, Vec to, float radius) { cylinder(from, to, radius, radius, 5, false); }

void wire(Vec from, Vec to, float sag, float min_pixels, int segments) {
    constexpr int sides = 4;
    int object = ++pen.object;

    auto point = [&](float t) {
        Vec p = from + (to - from) * t;
        p.y -= 4 * sag * t * (1 - t);
        return p;
    };
    for (int i = 0; i < segments; i++) {
        Vec p = point(i / (float)segments), q = point((i + 1) / (float)segments);
        float radius = std::max(.008f, pixels_at((p.z + q.z) / 2, min_pixels));
        cylinder(p, q, radius, radius, sides, false);
        // the whole wire is one object, or every joint would get an outline
        for (size_t k = triangles.size() - 2 * sides; k < triangles.size(); k++) triangles[k].object = object;
    }
    pen.object = object;
}
