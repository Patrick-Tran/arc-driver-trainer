// Arena floor with a 0.5 m grid and stronger 1 m lines, to judge speed and distance.
shader_type spatial;

uniform vec4 base_color : source_color = vec4(0.17, 0.18, 0.2, 1.0);
uniform vec4 minor_color : source_color = vec4(0.27, 0.29, 0.32, 1.0);
uniform vec4 major_color : source_color = vec4(0.4, 0.42, 0.46, 1.0);
uniform float minor_step = 0.5;
uniform float major_step = 1.0;
uniform float line_width = 0.012;

varying vec3 world_pos;

void vertex() {
    world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

// aa: screen-space size of one pixel in world units, for anti-aliased lines.
float grid_line(vec2 p, vec2 aa, float spacing, float width) {
    vec2 dist = abs(fract(p / spacing + 0.5) - 0.5) * spacing;
    vec2 line = 1.0 - smoothstep(vec2(width * 0.5) - aa, vec2(width * 0.5) + aa, dist);
    return max(line.x, line.y);
}

void fragment() {
    vec2 p = world_pos.xz;
    vec2 aa = max(fwidth(p), vec2(1e-4));
    vec3 c = mix(base_color.rgb, minor_color.rgb, grid_line(p, aa, minor_step, line_width));
    c = mix(c, major_color.rgb, grid_line(p, aa, major_step, line_width * 1.6));
    ALBEDO = c;
    ROUGHNESS = 0.85;
}
