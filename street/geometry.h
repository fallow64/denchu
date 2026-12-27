// Vectors, triangles, and the few shapes the street is built from.
#pragma once

#include <cstdint>
#include <vector>

struct Vec {
    float x, y, z;
    Vec operator+(Vec b) const { return {x + b.x, y + b.y, z + b.z}; }
    Vec operator-(Vec b) const { return {x - b.x, y - b.y, z - b.z}; }
    Vec operator*(float s) const { return {x * s, y * s, z * s}; }
    float operator[](int axis) const { return axis == 0 ? x : axis == 1 ? y : z; }
};

float dot(Vec a, Vec b);
Vec cross(Vec a, Vec b);
Vec normalize(Vec a);

// x points right, y up, z away from the camera. One unit is one metre and the ground is y = 0.
namespace camera {
constexpr Vec position = {0, 5.5, 0};
constexpr float aspect = 16. / 9;
constexpr float focal = .55;              // in picture widths
constexpr float vanishing_x = .62;        // where the end of the street is, as a fraction of the picture
constexpr float vanishing_y = .78;        // low, with no tilt, so everything vertical stays vertical
}

// How thick a line at distance z has to be to cover this many pixels of a 3840 pixel wide picture.
float pixels_at(float z, float pixels);

enum class Material : uint8_t {
    Plain, Roof, Blocks, Road, Glass, LitGlass, VendingFront, Lamp, Stripes, Siding, Red, Ground, Concrete
};

struct Triangle {
    Vec corner, edge1, edge2, normal;
    int object;                           // outlines are drawn where one object ends and another begins
    Material material;
    float tone;                           // 0 = black, 1 = white
    bool smooth;                          // part of a round shape: no outline between its facets
    bool shadow_only;                     // casts a shadow but is not seen itself
};

// What the next shape will be made of.
struct Pen {
    Material material = Material::Plain;
    float tone = .9;
    bool smooth = false;
    bool shadow_only = false;
    int object = 0;

    void use(Material new_material, float new_tone) { material = new_material; tone = new_tone; }
};

extern std::vector<Triangle> triangles;
extern Pen pen;

void triangle(Vec a, Vec b, Vec c);
void quad(Vec a, Vec b, Vec c, Vec d);
void box(Vec low, Vec high);
void cylinder(Vec from, Vec to, float radius_from, float radius_to, int sides = 12, bool caps = true);
void rod(Vec from, Vec to, float radius);
// A hanging wire. It never gets thinner than `min_pixels` in the picture, however far away it is.
void wire(Vec from, Vec to, float sag, float min_pixels = 1.1, int segments = 26);
