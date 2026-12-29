#include "world.gdshaderinc"
const float STAY = 0.80;      // it moves this much of the way with you, so walking the whole island hardly shifts it: that is what makes it look miles off
varying vec3 wg; varying vec3 wn;
vec3 beyond(vec3 g_, vec3 eye_) { return g_ + eye_ * STAY; }
