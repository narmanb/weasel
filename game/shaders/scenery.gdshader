shader_type spatial;
render_mode cull_back;
// Trunks and rocks melt away where they stand between the camera and the weasel.
#define SEE_THROUGH
#include "res://shaders/prop.gdshaderinc"
