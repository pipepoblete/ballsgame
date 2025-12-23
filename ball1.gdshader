shader_type canvas_item;

void fragment() {
	vec2 uv = (UV * 2.0 - 1.0);
    float d = length(uv);
    if (d > 1.0) discard;      // cuts corners into a circle
    COLOR = vec4(1.0,1.0,1.0,1.0); // white, change later or tint in inspector
}

//void light() {
//	// Called for every pixel for every light affecting the CanvasItem.
//	// Uncomment to replace the default light processing function with this one.
//}
