// Finds what a ray hits, using a tree of boxes around the triangles.
#pragma once

#include <functional>

#include "geometry.h"

struct Hit {
    float distance;
    int triangle;                         // index into `triangles`, or -1 for the sky
};

// Call once, after the last triangle was added.
void build_tree();

// The nearest thing the ray hits.
Hit trace(Vec origin, Vec direction, float max_distance);

// Whether anything is in the way. Quicker than trace(), and sees shadow_only triangles too.
bool is_blocked(Vec origin, Vec direction, float max_distance);

// Runs work(0) ... work(count - 1) on several threads. A few are left free so that the computer stays usable.
void in_parallel(int count, std::function<void(int)> work);
