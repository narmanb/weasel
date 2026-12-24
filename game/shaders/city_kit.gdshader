shader_type spatial;
render_mode cull_back;
// Fences, sheds and benches: tinted, and never in the way of the view.
#define TINTED
#define SEE
#include "res://shaders/city.gdshaderinc"
