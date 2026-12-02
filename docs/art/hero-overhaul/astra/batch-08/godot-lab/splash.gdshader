shader_type canvas_item;
render_mode unshaded;
uniform sampler2D artwork : source_color, filter_linear, repeat_disable;
uniform sampler2D static_plate : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_arc : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_lock : source_color, filter_linear, repeat_disable;
uniform sampler2D cloth_fold : source_color, filter_linear, repeat_disable;
uniform sampler2D cloth_tip : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_upper : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_crown_stream : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_left_trails : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_middle_stream : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_under_arm : source_color, filter_linear, repeat_disable;
uniform sampler2D hair_right_wisps : source_color, filter_linear, repeat_disable;
uniform sampler2D specular_fields : filter_linear, repeat_disable;
uniform sampler2D gaze_field : filter_linear, repeat_disable;
uniform float gaze_amount : hint_range(0.0, 1.0) = 0.0;
uniform float phase = 0.0;
uniform float sword_cycle = 1.0;
uniform float viewport_aspect = 1.7777778;
uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float wind_strength : hint_range(0.0, 1.0) = 1.0;
uniform float shine_strength : hint_range(0.0, 1.0) = 1.0;
uniform float source_aspect = 1.7768332;
// Separate straight-alpha RGBA surfaces, anchored to a fixed root.
// A traveling bend and slight width/height changes approximate the roll of cloth in wind.
vec2 wind_uv(vec2 q, float t, float tip, float root, float center, float amp, float twist, float lag) {
    float k = strength * wind_strength;
    float sx = 1.0 + k * 0.018 * (cos(2.0*t + lag) - cos(lag));
    float x = (q.x-root)*(tip-root) > 0.0 ? root + (q.x - root) / sx : q.x;
    float w = smoothstep(0.0, 1.0, clamp((root - x) / (root - tip), 0.0, 1.0));
    float a = lag - w * 1.2;
    float dy = k * w * amp / 941.0 * 0.85 * (sin(2.0*t + a) - sin(a));
    float sy = 1.0 + k * w * twist * (cos(2.0*t + a) - cos(a));
    return vec2(x, center + (q.y - center - dy) / sy);
}
float inside_layer(vec2 q) {
    return (any(lessThan(q, vec2(0.0))) || any(greaterThan(q, vec2(1.0)))) ? 0.0 : 1.0;
}
vec3 over_layer(vec3 dst, vec4 src) { return src.rgb * src.a + dst * (1.0 - src.a); }
float star(vec2 q, vec2 center, float t, float lag, float radius) {
    vec2 d = abs((q - center) * vec2(source_aspect, 1.0)) / radius;
    float r = length(d);
    float pulse = pow(max(0.0, cos(t + lag)), 6.0);
    float core = exp(-dot(d,d) * 13.0);
    float cross_x = exp(-d.y*d.y*115.0 - d.x*d.x*2.8);
    float cross_y = exp(-d.x*d.x*115.0 - d.y*d.y*2.8);
    float halo = exp(-dot(d,d)*3.6);
    return pulse * (0.48*core + 0.40*(cross_x+cross_y) + 0.22*halo) * (1.0-smoothstep(0.7,1.0,r));
}
void fragment() {
    vec2 p = UV - vec2(0.5);
    if (viewport_aspect > source_aspect) { p.y *= source_aspect / viewport_aspect; }
    else { p.x *= viewport_aspect / source_aspect; }
    // Static cover: no temporal camera transform, no deformation of scenery.
    vec2 q = p + vec2(0.5);
    float t = phase * TAU;
    vec2 eye_uv = q;
    eye_uv.x += strength * gaze_amount * texture(gaze_field, q).r * (5.0 / 1672.0);
    vec3 original = texture(artwork, eye_uv).rgb;
    vec3 rest = texture(static_plate, q).rgb;
    vec3 animated = rest;
    rest = over_layer(rest, texture(hair_arc, q));
    rest = over_layer(rest, texture(hair_lock, q));
    rest = over_layer(rest, texture(cloth_fold, q));
    rest = over_layer(rest, texture(cloth_tip, q));
    rest = over_layer(rest, texture(hair_upper, q));
    rest = over_layer(rest, texture(hair_crown_stream, q));
    rest = over_layer(rest, texture(hair_left_trails, q));
    rest = over_layer(rest, texture(hair_middle_stream, q));
    rest = over_layer(rest, texture(hair_under_arm, q));
    rest = over_layer(rest, texture(hair_right_wisps, q));
    vec2 uv_hair_arc = wind_uv(q,t,0.270000000, 0.403000000, 0.261101243, 22.000000000, 0.038000000, 0.000000000);
    animated = over_layer(animated, texture(hair_arc, clamp(uv_hair_arc, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_arc));
    vec2 uv_hair_lock = wind_uv(q,t,0.256000000, 0.489000000, 0.364120782, 28.000000000, 0.032000000, 0.800000000);
    animated = over_layer(animated, texture(hair_lock, clamp(uv_hair_lock, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_lock));
    vec2 uv_cloth_fold = wind_uv(q,t,0.187000000, 0.374000000, 0.831261101, 30.000000000, 0.040000000, 1.350000000);
    animated = over_layer(animated, texture(cloth_fold, clamp(uv_cloth_fold, vec2(0.0), vec2(1.0))) * inside_layer(uv_cloth_fold));
    vec2 uv_cloth_tip = wind_uv(q,t,0.124000000, 0.240000000, 0.937833037, 24.000000000, 0.032000000, 2.100000000);
    animated = over_layer(animated, texture(cloth_tip, clamp(uv_cloth_tip, vec2(0.0), vec2(1.0))) * inside_layer(uv_cloth_tip));
    vec2 uv_hair_upper = wind_uv(q,t,0.400000000, 0.640000000, 0.245000000, 17.000000000, 0.021000000, 1.100000000);
    animated = over_layer(animated, texture(hair_upper, clamp(uv_hair_upper, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_upper));
    vec2 uv_hair_crown_stream = wind_uv(q,t,0.455000000, 0.660000000, 0.174000000, 12.000000000, 0.018000000, 2.100000000);
    animated = over_layer(animated, texture(hair_crown_stream, clamp(uv_hair_crown_stream, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_crown_stream));
    vec2 uv_hair_left_trails = wind_uv(q,t,0.200000000, 0.440000000, 0.480000000, 23.000000000, 0.021000000, 1.650000000);
    animated = over_layer(animated, texture(hair_left_trails, clamp(uv_hair_left_trails, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_left_trails));
    vec2 uv_hair_middle_stream = wind_uv(q,t,0.435000000, 0.670000000, 0.300000000, 15.000000000, 0.015000000, 2.700000000);
    animated = over_layer(animated, texture(hair_middle_stream, clamp(uv_hair_middle_stream, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_middle_stream));
    vec2 uv_hair_under_arm = wind_uv(q,t,0.545000000, 0.690000000, 0.470000000, 15.000000000, 0.016000000, 3.300000000);
    animated = over_layer(animated, texture(hair_under_arm, clamp(uv_hair_under_arm, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_under_arm));
    vec2 uv_hair_right_wisps = wind_uv(q,t,0.875000000, 0.780000000, 0.390000000, 14.000000000, 0.016000000, 4.100000000);
    animated = over_layer(animated, texture(hair_right_wisps, clamp(uv_hair_right_wisps, vec2(0.0), vec2(1.0))) * inside_layer(uv_hair_right_wisps));
    // Rest compensation preserves the canonical illustration and antialiased edges.
    vec3 c = clamp(original + animated - rest, 0.0, 1.0);
    vec2 spec = texture(specular_fields,q).rg;
    // Hilt to visible blade tip, alternating 8-second cycles.
    float blade_phase = clamp((phase * 8.0 - 0.8) / 2.5, 0.0, 1.0);
    vec2 hilt = vec2(0.525, 0.455);
    vec2 axis = vec2(0.0, 0.865) - hilt;
    float along = dot(q-hilt, axis) / dot(axis, axis);
    float d = (along - blade_phase) / 0.075;
    float blade = sword_cycle * spec.r * exp(-d*d) * 2.1 * smoothstep(0.0,0.055,blade_phase) * (1.0-smoothstep(0.945,1.0,blade_phase));
    float armor_phase = fract(phase + 0.48);
    float armor_d = (q.y + 0.32*q.x - (0.21+1.08*armor_phase)) / 0.063;
    float metal = spec.g * exp(-armor_d*armor_d)*1.25 * pow(sin(PI*armor_phase),2.0);
    float sparkle = 0.0;
    sparkle += star(q,vec2(0.649,143.0/563.0),t,1.4,0.023);
    sparkle += star(q,vec2(0.768,190.0/563.0),t,4.2,0.023);
    sparkle += star(q,vec2(0.801,322.0/563.0),t,2.1,0.023);
    sparkle += star(q,vec2(0.657,482.0/563.0),t,5.3,0.022);
    float light = strength * shine_strength * (blade + metal + 1.8* sparkle);
    c = 1.0 - (1.0-c) * (1.0-clamp(light*vec3(1.0,0.83,0.48),0.0,0.95));
    COLOR = vec4(c,1.0);
}
