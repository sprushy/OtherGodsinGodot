shader_type canvas_item;
render_mode unshaded;
uniform sampler2D eye_mask;
uniform sampler2D breath_mask;
uniform float eye_open;
uniform float eye_light;
uniform float ambient_light;
uniform float breath;
uniform float awareness;
uniform float drift;
uniform float ember;

// Inverse deformation: compress the eye aperture and stretch the surrounding
// painted lids toward it. The deformation fades at the edges of each socket.
vec2 blink_eye(vec2 p, vec2 center, float angle, float openness, inout float lid_dark) {
    float c = cos(angle), s = sin(angle);
    vec2 d = p - center;
    float u = d.x*c + d.y*s;
    float v = -d.x*s + d.y*c;
    float gate = 1.0 - smoothstep(0.048, 0.088, abs(u));
    float h = 0.024 * gate;
    float r = 0.080;
    float aperture = max(0.028, openness);
    float h2 = max(h*aperture, 0.00001);
    float av = abs(v);
    float mapped = av;
    if (av < r) {
        mapped = av < h2 ? av/aperture : h + (av-h2)*(r-h)/max(r-h2, 0.00001);
    }
    float shift = (mapped-av)*sign(v)*gate;
    lid_dark = max(lid_dark, (1.0-smoothstep(0.002,0.010,av))*(1.0-smoothstep(0.032,0.068,abs(u)))*pow(1.0-openness,4.0));
    return p + vec2(-s,c)*shift;
}
varying vec4 vertex_tint;
void vertex() { vertex_tint = COLOR; }
void fragment() {
    vec4 tint = vertex_tint;
    // Overscan keeps the square filled; muzzle moves more than the forehead.
    vec2 p = vec2(0.5)+(UV-vec2(0.5))/(1.032 + breath*0.010);
    float muzzle = smoothstep(0.38,0.90,p.y);
    p.y -= breath*0.009*muzzle;
    p.x -= (p.x-0.5)*breath*0.021*muzzle;
    p.x += drift*0.003;
    float lid_dark = 0.0;
    p = blink_eye(p,vec2(0.326,0.294),0.43,eye_open,lid_dark);
    p = blink_eye(p,vec2(0.682,0.293),-0.43,eye_open,lid_dark);
    vec3 col = texture(TEXTURE,p).rgb;
    float eye = texture(eye_mask,p).r;
    float mist = texture(breath_mask,p).r;
    col *= 1.0 - lid_dark*0.48;
    col -= eye*(1.0-awareness)*vec3(0.22,0.19,0.14);
    // Tint only the existing eye mask, preserving the painted eye structure.
    float eye_luma = dot(max(col, vec3(0.0)), vec3(0.2126, 0.7152, 0.0722));
    vec3 blue_eye = eye_luma * vec3(0.48, 0.62, 1.10);
    col = mix(col, blue_eye, smoothstep(0.025, 0.65, eye) * 0.82);
    col += eye*eye_light*eye_open*vec3(0.025,0.055,0.15);
    col += mist*ambient_light*vec3(0.12,0.16,0.18);
    vec2 md = (p-vec2(0.5,0.61))*vec2(5.1,7.2);
    float heat = exp(-dot(md,md));
    col += heat * ember * vec3(0.047,0.006,0.003);
    COLOR = vec4(clamp(col,vec3(0.0),vec3(1.0)),1.0)*tint;
}
