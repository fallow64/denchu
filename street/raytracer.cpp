#include "raytracer.h"

#include <algorithm>
#include <atomic>
#include <cmath>
#include <thread>

namespace {

struct Bounds {
    Vec low = {1e9, 1e9, 1e9};
    Vec high = {-1e9, -1e9, -1e9};

    void add(Vec p) {
        low = {std::min(low.x, p.x), std::min(low.y, p.y), std::min(low.z, p.z)};
        high = {std::max(high.x, p.x), std::max(high.y, p.y), std::max(high.z, p.z)};
    }
    void add(const Triangle &t) {
        add(t.corner);
        add(t.corner + t.edge1);
        add(t.corner + t.edge2);
    }
    void add(const Bounds &b) {
        add(b.low);
        add(b.high);
    }
    // proportional to the surface
    float area() const {
        Vec size = high - low;
        return size.x < 0 ? 0.f : size.x * size.y + size.y * size.z + size.z * size.x;
    }
};

struct Node {
    Bounds bounds;
    int left = -1, right = -1;            // both -1 in a leaf
    int first, count;                     // the triangles below this node, as a range of `order`
    bool is_leaf() const { return left < 0; }
};

std::vector<Node> nodes;
std::vector<int> order;                   // triangle indices, sorted so that every node owns one range
std::vector<Vec> centers;

struct Split {
    int axis = -1;                        // -1: no useful split found
    float position = 0;
};

// Tries a few planes along each axis and takes the one that should make tracing cheapest: the usual "surface area
// heuristic", which expects a box to be hit in proportion to its surface.
Split find_split(int first, int last, const Bounds &center_bounds) {
    constexpr int bins = 12;
    Split best;
    float best_cost = 1e30;

    for (int axis = 0; axis < 3; axis++) {
        float low = center_bounds.low[axis], high = center_bounds.high[axis];
        if (high - low < 1e-5) continue;

        Bounds bin_bounds[bins];
        int bin_count[bins] = {};
        for (int i = first; i < last; i++) {
            int bin = std::min(bins - 1, int((centers[order[i]][axis] - low) / (high - low) * bins));
            bin_count[bin]++;
            bin_bounds[bin].add(triangles[order[i]]);
        }
        for (int cut = 1; cut < bins; cut++) {
            Bounds below, above;
            int count_below = 0, count_above = 0;
            for (int bin = 0; bin < bins; bin++) {
                if (!bin_count[bin]) continue;
                (bin < cut ? below : above).add(bin_bounds[bin]);
                (bin < cut ? count_below : count_above) += bin_count[bin];
            }
            if (!count_below || !count_above) continue;
            float cost = count_below * below.area() + count_above * above.area();
            if (cost < best_cost) {
                best_cost = cost;
                best = {axis, low + (high - low) * cut / bins};
            }
        }
    }
    return best;
}

int build_node(int first, int last) {
    Node node;
    node.first = first;
    node.count = last - first;
    Bounds center_bounds;
    for (int i = first; i < last; i++) {
        node.bounds.add(triangles[order[i]]);
        center_bounds.add(centers[order[i]]);
    }
    int index = nodes.size();
    nodes.push_back(node);
    if (node.count <= 4) return index;

    Split split = find_split(first, last, center_bounds);
    int middle = (first + last) / 2;
    if (split.axis >= 0) {
        auto is_below = [&](int i) { return centers[i][split.axis] < split.position; };
        int cut = std::partition(order.begin() + first, order.begin() + last, is_below) - order.begin();
        if (cut != first && cut != last) middle = cut;
    }
    int left = build_node(first, middle), right = build_node(middle, last);
    nodes[index].left = left;             // not through a reference: the vector has grown in between
    nodes[index].right = right;
    return index;
}

bool ray_meets(const Bounds &bounds, Vec origin, Vec inverse_direction, float max_distance) {
    float enter = 0, leave = max_distance;
    for (int axis = 0; axis < 3; axis++) {
        float near = (bounds.low[axis] - origin[axis]) * inverse_direction[axis];
        float far = (bounds.high[axis] - origin[axis]) * inverse_direction[axis];
        if (near > far) std::swap(near, far);
        enter = std::max(enter, near);
        leave = std::min(leave, far);
    }
    return enter <= leave;
}

// Möller and Trumbore's method. Returns the distance, or -1 for a miss.
float ray_triangle(const Triangle &t, Vec origin, Vec direction) {
    Vec p = cross(direction, t.edge2);
    float determinant = dot(t.edge1, p);
    if (fabsf(determinant) < 1e-12) return -1;
    float inverse = 1 / determinant;

    Vec from_corner = origin - t.corner;
    float u = inverse * dot(from_corner, p);
    if (u < 0 || u > 1) return -1;
    Vec q = cross(from_corner, t.edge1);
    float v = inverse * dot(direction, q);
    if (v < 0 || u + v > 1) return -1;
    return inverse * dot(t.edge2, q);
}

template <bool any_hit>
Hit walk_tree(Vec origin, Vec direction, float max_distance) {
    Vec inverse = {1 / direction.x, 1 / direction.y, 1 / direction.z};
    Hit hit = {max_distance, -1};
    int main_axis = fabsf(direction.x) > fabsf(direction.z) ? 0 : 2;

    int to_visit[64], waiting = 0;
    to_visit[waiting++] = 0;
    while (waiting) {
        const Node &node = nodes[to_visit[--waiting]];
        if (!ray_meets(node.bounds, origin, inverse, hit.distance)) continue;

        if (!node.is_leaf()) {            // the nearer half goes on top of the pile
            bool backwards = direction[main_axis] < 0;
            to_visit[waiting++] = backwards ? node.left : node.right;
            to_visit[waiting++] = backwards ? node.right : node.left;
            continue;
        }
        for (int i = node.first; i < node.first + node.count; i++) {
            const Triangle &t = triangles[order[i]];
            if (!any_hit && t.shadow_only) continue;
            float distance = ray_triangle(t, origin, direction);
            if (distance > 1e-4 && distance < hit.distance) {
                hit = {distance, order[i]};
                if (any_hit) return hit;
            }
        }
    }
    return hit;
}

}   // namespace

void build_tree() {
    for (size_t i = 0; i < triangles.size(); i++) {
        const Triangle &t = triangles[i];
        order.push_back(i);
        centers.push_back(t.corner + (t.edge1 + t.edge2) * (1 / 3.f));
    }
    build_node(0, triangles.size());
}

Hit trace(Vec origin, Vec direction, float max_distance) { return walk_tree<false>(origin, direction, max_distance); }

bool is_blocked(Vec origin, Vec direction, float max_distance) {
    return walk_tree<true>(origin, direction, max_distance).triangle >= 0;
}

void in_parallel(int count, std::function<void(int)> work) {
    std::atomic<int> next = 0;
    std::vector<std::thread> threads;
    int thread_count = std::max(1, (int)std::thread::hardware_concurrency() - 4);
    for (int i = 0; i < thread_count; i++)
        threads.emplace_back([&] {
            for (int job; (job = next++) < count;) work(job);
        });
    for (auto &thread : threads) thread.join();
}
