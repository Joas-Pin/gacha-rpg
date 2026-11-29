shader_type canvas_item;
// Localized upper-body warp of the original flat sprite; not a skeletal rig.
uniform float motion = 0.0;
uniform float phase = 0.0;
varying vec4 vertex_color;
void vertex() {
	vertex_color = COLOR;
}
void fragment() {
	vec2 uv = UV;
	float weight = (1.0-smoothstep(0.15,0.88,uv.y))*sin(uv.x*3.14159265);
	uv.x += sin(phase+uv.y*5.0)*motion*weight;
	uv.y += cos(phase*0.8+uv.x*3.0)*motion*0.35*weight;
	vec4 tex = texture(TEXTURE,clamp(uv,vec2(0.0),vec2(1.0)));
	COLOR = tex*vertex_color;
}
