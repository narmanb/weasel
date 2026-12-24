shader_type spatial;
render_mode cull_back;
// The rest of the suburb, drawn in bulk with a tint per house.
#define TINTED
#include "res://shaders/city.gdshaderinc"
