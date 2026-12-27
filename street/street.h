#pragma once

#include <vector>

#include "geometry.h"

// Fills `triangles` with the street.
void build_street();

// The far ends of the pole's four crossarms (counted from the top) have the insulators that the desktop hangs its live
// wires on.
Vec live_wire_end(int crossarm);

extern std::vector<Vec> street_lamps;
