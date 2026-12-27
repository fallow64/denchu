// town: draws the street behind the denchū desktop.
//
//     town OUTPUT_FOLDER [MINUTE [ROAD_TEXT.pgm]]
//
// It does not make finished pictures. It makes masks, and the desktop's shader (desktop/components/town.frag) colours them live:
//
//     base.png        red = ink lines, green = tone, blue = nearness
//     emis.png        red = things that give light, green = glass, blue = things that are red
//     sun-MMMM.png    white where the sun does not reach, for every ten minutes from 5:00 (0300) to 19:00 (1140)
//     lamps.png       black where the street lamps reach
//
// MINUTE (minutes since midnight) makes a quick preview: smaller, and only the sun of that minute. -1 makes everything.
// ROAD_TEXT is a black and white picture that is painted on the road.
//
// At the end it prints where the four live wires end in the picture. Those numbers belong in `ends` in desktop/components/Town.qml.
#include <algorithm>
#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <functional>
#include <string>

#include "raytracer.h"
#include "street.h"

using std::clamp;
using std::max;
using std::min;
using std::string;
using std::vector;

constexpr float sky_distance = 1e4;       // stands for "nothing there"

// The direction from the camera through a point of the picture.
static Vec camera_ray(float x, float y, int width, int height) {
    float u = x / width, v = y / height;
    return normalize(Vec{(u - camera::vanishing_x) / camera::focal,
                         (camera::vanishing_y - v) / (camera::focal * camera::aspect), 1});
}

static void save_png(const string &path, int width, int height, int channels, const vector<uint8_t> &pixels) {
    string size = std::to_string(width) + "x" + std::to_string(height);
    string format = channels == 3 ? "rgb" : "gray";
    string smaller = channels == 1 ? "-depth 4 " : "";
    string command = "magick -size " + size + " -depth 8 " + format + ":- " + smaller + "-strip '" + path + "'";
    FILE *magick = popen(command.c_str(), "w");
    fwrite(pixels.data(), 1, pixels.size(), magick);
    pclose(magick);
}

// ---------------------------------------------------------------- the text on the road

static struct {
    vector<uint8_t> pixels;
    int width = 0, height = 0;
} road_text;

static void load_road_text(const char *path) {
    FILE *file = fopen(path, "rb");
    if (!file) return;
    if (fscanf(file, "P5 %d %d 255", &road_text.width, &road_text.height) == 2) {
        fgetc(file);
        road_text.pixels.resize(road_text.width * road_text.height);
        if (fread(road_text.pixels.data(), 1, road_text.pixels.size(), file) != road_text.pixels.size()) road_text.pixels.clear();
    }
    fclose(file);
}

static bool road_text_at(float x, float z) {
    constexpr float left = -1.9, right = .9, near = 12, far = 22;
    if (road_text.pixels.empty() || !(x > left && x < right && z > near && z < far)) return false;
    int column = (x - left) / (right - left) * road_text.width;
    int row = (1 - (z - near) / (far - near)) * road_text.height;
    column = clamp(column, 0, road_text.width - 1);
    row = clamp(row, 0, road_text.height - 1);
    return road_text.pixels[row * road_text.width + column] > 128;
}

// ---------------------------------------------------------------- what surfaces look like

struct Surface {
    float ink = 0, tone = 1, light = 0, glass = 0, red = 0;
};

// 1 on lines of this width that repeat every `spacing`, 0 between them.
static float line_at(float position, float spacing, float width) {
    float fraction = position / spacing - floorf(position / spacing);
    return fraction * spacing < width ? 1 : 0;
}

static void paint_road(Vec p, Surface &surface) {
    constexpr float paint = 1.25;
    if (fabsf(fabsf(p.x) - 2.55f) < .07) surface.tone = paint;      // edge lines
    if (road_text_at(p.x, p.z)) surface.tone = paint;
    for (float crossing : {40.f, 86.f}) {
        bool stripe = (int)floorf((p.x + 10) / .45) & 1;
        if (p.z > crossing && p.z < crossing + 3.5 && fabsf(p.x) < 2.7 && stripe) surface.tone = paint;
    }
    float dx = p.x - .9, dz = p.z - 27;                             // manhole cover
    float radius = sqrtf(dx * dx + dz * dz);
    if (radius < .36) {
        bool checker = ((int)floorf((p.x + 50) / .08) + (int)floorf((p.z + 50) / .08)) & 1;
        surface.ink = radius > .33 ? 1 : checker ? .35 : 0;
    }
}

static Surface surface_at(const Triangle &t, Vec p) {
    Surface surface;
    surface.tone = t.tone;
    float line = max(.012f, pixels_at(p.z, 1.0));                   // thinnest line that is still visible from here
    float along = fabsf(t.normal.x) > fabsf(t.normal.z) ? p.z : p.x;   // horizontally along the wall
    float fade = exp(-p.z / 45);                                    // patterns disappear in the distance

    switch (t.material) {
    case Material::Roof: {                                          // rows of tiles, every other one shifted
        bool odd = (int)floorf(p.y / .13) & 1;
        float rows = line_at(p.y, .13, line * .8f) * .8f;
        float tiles = line_at(along + odd * .14f, .28, line * .7f) * .45f;
        surface.ink = max(rows, tiles) * fade;
        break;
    }
    case Material::Siding:
        surface.ink = line_at(p.y, .32, line * .7f) * .35f * fade;
        break;
    case Material::Blocks:
        if (fabsf(t.normal.y) < .5) {
            int row = floorf(p.y / .2);
            float joints = line_at(along + (row & 1) * .2f, .4, line * .8f);
            surface.ink = max(line_at(p.y, .2, line * .8f), joints) * .55f * fade;
        }
        break;
    case Material::Glass:
        surface.glass = 1;
        break;
    case Material::LitGlass:
        surface.glass = 1;
        surface.light = .75;
        break;
    case Material::VendingFront: {                                  // rows of cans in different tones
        surface.light = 1;
        int row = floorf(p.y / .2), can = floorf(along / .13);
        if (line_at(p.y, .2, .03f)) surface.ink = .7;
        else surface.tone = .5 + .5 * ((row * 7 + can * 13) % 5) / 5.f;
        break;
    }
    case Material::Lamp:
        surface.light = 1;
        break;
    case Material::Red:
        surface.red = 1;
        break;
    case Material::Stripes: {                                       // the warning stripes around the foot of a pole
        float turn = (p.y + p.x * 1.0f) / .36;
        surface.red = (turn - floorf(turn)) < .5 ? .5 : 0;
        if (surface.red == 0) surface.tone = .12;
        break;
    }
    case Material::Road:
        if (t.normal.y > .5) paint_road(p, surface);
        break;
    default:
        break;
    }
    return surface;
}

// ---------------------------------------------------------------- base.png and emis.png

struct Sample {
    int object = -1;
    float z = sky_distance;
    Vec normal = {0, 0, 0};
    bool smooth = false;
    Surface surface;
    bool is_sky() const { return z > 9000; }
};

static Sample look(Vec direction) {
    Sample sample;
    Hit hit = trace(camera::position, direction, 5000);
    if (hit.triangle < 0) return sample;

    const Triangle &t = triangles[hit.triangle];
    Vec point = camera::position + direction * hit.distance;
    Vec normal = t.normal;
    if (dot(normal, direction) > 0) normal = normal * -1;
    return {t.object, point.z, normal, t.smooth, surface_at(t, point)};
}

// How much of an outline there should be between two neighbouring samples.
static float edge_between(const Sample &a, const Sample &b) {
    if (a.is_sky() && b.is_sky()) return 0;
    float z = min(a.z, b.z);
    float weight = z < 14 ? 1 : .35 + .65 * exp(-(z - 14) / 60);    // lighter in the distance
    if (a.object != b.object) {
        float depth_step = fabsf(a.z - b.z) / z;
        return weight * (depth_step > .02 ? 1.f : .75f);
    }
    bool is_crease = !a.smooth && dot(a.normal, b.normal) < .9;
    return is_crease ? weight * .8f : 0;
}

// `oversampling` rays per pixel, each way.
static void draw_base(const string &folder, int width, int height, int oversampling) {
    const int fine_width = width * oversampling;
    vector<uint8_t> base(width * height * 3), emission(width * height * 3);

    // In strips, so that only a few rows of samples are in memory at once. Each strip has a margin for its outlines.
    constexpr int strip_rows = 24;
    in_parallel((height + strip_rows - 1) / strip_rows, [&](int strip) {
        int first_row = strip * strip_rows, last_row = min(height, first_row + strip_rows);
        int fine_top = first_row * oversampling - oversampling, fine_bottom = last_row * oversampling + oversampling;
        int fine_rows = fine_bottom - fine_top;

        vector<Sample> samples((size_t)fine_width * fine_rows);
        for (int y = 0; y < fine_rows; y++)
            for (int x = 0; x < fine_width; x++)
                samples[(size_t)y * fine_width + x] = look(camera_ray(x + .5, fine_top + y + .5, fine_width, height * oversampling));

        for (int row = first_row; row < last_row; row++) {
            for (int column = 0; column < width; column++) {
                float ink = 0, tone = 0, nearness = 0, light = 0, glass = 0, red = 0;
                for (int j = 0; j < oversampling; j++) {
                    for (int i = 0; i < oversampling; i++) {
                        int x = column * oversampling + i, y = row * oversampling + j - fine_top;
                        const Sample &sample = samples[(size_t)y * fine_width + x];

                        int reach = oversampling / 2;
                        const int neighbours[4][2] = {{reach, 0}, {-reach, 0}, {0, reach}, {0, -reach}};
                        float edge = 0;
                        for (auto &[dx, dy] : neighbours) {
                            if (x + dx < 0 || x + dx >= fine_width) continue;
                            edge = max(edge, edge_between(sample, samples[(size_t)(y + dy) * fine_width + x + dx]));
                        }
                        ink += max(edge, sample.surface.ink);
                        tone += sample.surface.tone;
                        nearness += sample.is_sky() ? 0 : .12 + .88 * exp(-sample.z / 110);
                        light += sample.surface.light;
                        glass += sample.surface.glass;
                        red += sample.surface.red;
                    }
                }
                float share = 1.f / (oversampling * oversampling);
                auto to_byte = [&](float sum) { return (uint8_t)clamp(sum * share * 255.f, 0.f, 255.f); };
                size_t at = ((size_t)row * width + column) * 3;
                base[at] = to_byte(ink);
                base[at + 1] = to_byte(tone * .8f);                 // leaves room for paint that is brighter than white
                base[at + 2] = to_byte(nearness);
                emission[at] = to_byte(light);
                emission[at + 1] = to_byte(glass);
                emission[at + 2] = to_byte(red);
            }
        }
    });
    save_png(folder + "/base.png", width, height, 3, base);
    save_png(folder + "/emis.png", width, height, 3, emission);
}

// ---------------------------------------------------------------- shadows

// A visible point, and which way its surface faces. All shadow masks look at the same points.
struct GroundPoint {
    Vec position, normal;
    bool is_sky = true;
};
static vector<GroundPoint> visible_points;

static void find_visible_points(int width, int height) {
    visible_points.resize((size_t)width * height);
    in_parallel(height, [&](int y) {
        for (int x = 0; x < width; x++) {
            Vec direction = camera_ray(x + .5, y + .5, width, height);
            Hit hit = trace(camera::position, direction, 5000);
            if (hit.triangle < 0) continue;
            Vec normal = triangles[hit.triangle].normal;
            if (dot(normal, direction) > 0) normal = normal * -1;
            Vec position = camera::position + direction * hit.distance + normal * .003;   // just off the surface
            visible_points[(size_t)y * width + x] = {position, normal, false};
        }
    });
}

// Saves darkness(point) for every pixel: 0 = lit, 1 = dark.
static void draw_mask(const string &path, int width, int height, int oversampling, std::function<float(const GroundPoint &)> darkness) {
    vector<uint8_t> pixels(width * height);
    in_parallel(height, [&](int y) {
        for (int x = 0; x < width; x++) {
            float sum = 0;
            for (int j = 0; j < oversampling; j++) {
                for (int i = 0; i < oversampling; i++) {
                    size_t row = y * oversampling + j, column = x * oversampling + i;
                    const GroundPoint &point = visible_points[row * width * oversampling + column];
                    if (!point.is_sky) sum += darkness(point);
                }
            }
            pixels[(size_t)y * width + x] = clamp(sum / (oversampling * oversampling) * 255, 0.f, 255.f);
        }
    });
    save_png(path, width, height, 1, pixels);
}

// Towards the sun, in Tokyo, late in October. The street looks south.
static Vec sun_direction(int minute) {
    constexpr float latitude = 35.66 * M_PI / 180, declination = -.12;
    float hour_angle = (minute - 720) / 1440.f * 2 * M_PI;
    float sin_altitude = sinf(latitude) * sinf(declination) + cosf(latitude) * cosf(declination) * cosf(hour_angle);
    float altitude = max(asinf(sin_altitude), .03f);                // never quite sets, so shadows stay long
    float azimuth = atan2f(sinf(hour_angle), cosf(hour_angle) * sinf(latitude) - tanf(declination) * cosf(latitude));
    return normalize({sinf(azimuth) * cosf(altitude), sinf(altitude), cosf(azimuth) * cosf(altitude)});
}

static float sun_darkness(const GroundPoint &point, Vec sun) {
    if (dot(point.normal, sun) <= .02) return 1;                    // faces away
    return is_blocked(point.position, sun, 2000) ? 1 : 0;
}

static float lamp_darkness(const GroundPoint &point) {
    float light = 0;
    for (Vec lamp : street_lamps) {
        Vec to_lamp = lamp - point.position;
        float distance = sqrtf(dot(to_lamp, to_lamp));
        if (distance > 22) continue;
        Vec direction = to_lamp * (1 / distance);
        float facing = dot(point.normal, direction);
        if (facing <= 0) continue;
        float downward = clamp(direction.y * 2.2f, 0.f, 1.f);       // the hood keeps it from shining sideways
        float strength = clamp(1.3f * facing * 30 / (distance * distance + 6) * downward, 0.f, 1.f);
        if (strength < .02) continue;
        if (!is_blocked(point.position, direction, distance - .35)) light += strength;
    }
    return 1 - min(1.f, light);
}

// ----------------------------------------------------------------

int main(int argument_count, char **arguments) {
    string folder = argument_count > 1 ? arguments[1] : ".";
    int preview_minute = argument_count > 2 ? atoi(arguments[2]) : -1;
    bool preview = preview_minute >= 0;
    if (argument_count > 3) load_road_text(arguments[3]);

    build_street();
    build_tree();
    fprintf(stderr, "%zu triangles\n", triangles.size());

    int width = preview ? 1920 : 3840;
    draw_base(folder, width, width * 9 / 16, preview ? 2 : 3);

    constexpr int oversampling = 2;
    int mask_width = preview ? 1920 : 2560, mask_height = mask_width * 9 / 16;
    find_visible_points(mask_width * oversampling, mask_height * oversampling);
    for (int minute = 300; minute <= 1140; minute += 10) {
        if (preview && minute != preview_minute) continue;
        char name[32];
        snprintf(name, sizeof name, "/sun-%04d.png", minute);
        Vec sun = sun_direction(minute);
        draw_mask(folder + name, mask_width, mask_height, oversampling, [&](const GroundPoint &point) { return sun_darkness(point, sun); });
    }
    draw_mask(folder + "/lamps.png", mask_width, mask_height, oversampling, lamp_darkness);

    for (int arm = 0; arm < 4; arm++) {
        Vec end = live_wire_end(arm);
        printf("%.4f %.4f\n", camera::vanishing_x + camera::focal * end.x / end.z,
               camera::vanishing_y - camera::focal * camera::aspect * (end.y - camera::position.y) / end.z);
    }
}
