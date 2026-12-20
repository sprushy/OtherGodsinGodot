const int FOG_WAKE_COUNT = 12;

uniform vec2 brush_screen_scale = vec2(1.0);
uniform vec4 brush_segment;
uniform float brush_strength = 0.0;
uniform vec4 brush_wake[FOG_WAKE_COUNT];
uniform float brush_wake_strength[FOG_WAKE_COUNT];
uniform int brush_wake_count = 0;

vec4 fog_cursor_segment(vec2 screen_uv, vec4 segment, float strength) {
	vec2 start_to_end = (segment.zw - segment.xy) * brush_screen_scale;
	vec2 offset = (screen_uv - segment.xy) * brush_screen_scale;
	float along = clamp(dot(offset, start_to_end) / max(dot(start_to_end, start_to_end), 0.00001), 0.0, 1.0);
	vec2 away = offset - start_to_end * along;
	float distance_to_stroke = length(away);
	float cleared = (1.0 - smoothstep(0.22, 1.0, distance_to_stroke)) * strength;
	float pressure = smoothstep(0.10, 0.55, distance_to_stroke)
		* (1.0 - smoothstep(0.72, 1.37, distance_to_stroke)) * strength;
	return vec4(away / max(distance_to_stroke, 0.10) * pressure, cleared, pressure);
}

vec3 fog_cursor_brush(vec2 screen_uv) {
	if (brush_strength <= 0.0 && brush_wake_count == 0) {
		return vec3(0.0);
	}
	vec4 live = fog_cursor_segment(screen_uv, brush_segment, brush_strength);
	vec2 flow = live.xy;
	float clearing = live.z;
	float total_pressure = live.w;
	float peak_pressure = live.w;
	for (int i = 0; i < FOG_WAKE_COUNT; i++) {
		if (i >= brush_wake_count) {
			break;
		}
		vec4 wake = fog_cursor_segment(screen_uv, brush_wake[i], brush_wake_strength[i]);
		flow += wake.xy;
		clearing = max(clearing, wake.z);
		total_pressure += wake.w;
		peak_pressure = max(peak_pressure, wake.w);
	}
	// Average the direction where strokes meet so the displacement does not snap.
	return vec3(flow * peak_pressure / max(total_pressure, 0.00001), clearing);
}
