// The light behind one window as colour laid over everything seen through it.
shader_type spatial;
render_mode unshaded, blend_mul, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
#define TONE
#include "rays.gdshaderinc"
