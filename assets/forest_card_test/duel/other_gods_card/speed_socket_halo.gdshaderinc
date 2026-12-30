uniform vec4 tint : source_color = vec4(1.0, 0.065, 0.055, 1.0);
uniform float luminance = 1.0;

varying vec2 optical_position;
varying flat vec4 edge_0;
varying flat vec4 edge_1;
varying flat vec4 edge_2;
varying flat vec4 edge_3;
varying flat vec4 edge_4;
varying flat vec4 edge_5;
varying flat vec4 ridge_01;
varying flat vec4 ridge_23;
varying flat vec4 ridge_45;
varying flat float radius;
varying flat float facing;

// Match the physical light profile in other_gods_speed_indicator.gd.
const float FOLD_SPAN = 0.040;
const float FRONT_SPAN = 0.040;
const float FOLD_ANGLE = 2.45;
const float FOLD_RADIUS = 0.015;
const float EDGE_X = -0.481;
const float APEX_U = -0.02564565;
const float FOLD_START_U = APEX_U;
const float FRONT_CUT_SLOPE = 0.035;
const float FRONT_CORNER_RADIUS = 0.002;

vec3 lens_point(float u, float front_z, float across, float relief) {
	float t = clamp((u + FOLD_SPAN) / 0.008, 0.0, 1.0);
	float rounding = sqrt(max(0.0, 1.0 - (1.0 - t) * (1.0 - t)));
	float corner_t = clamp((FRONT_SPAN - u) / FRONT_CORNER_RADIUS, 0.0, 1.0);
	float corner_round = sqrt(max(0.0, 1.0 - (1.0 - corner_t) * (1.0 - corner_t)));
	across *= mix(0.88, 1.0, corner_round);
	u -= smoothstep(FRONT_SPAN - 0.018, FRONT_SPAN, u) * FRONT_CUT_SLOPE * (0.010 - across);
	float y = 0.022 - 0.64 * abs(u - APEX_U) + across * mix(0.45, 1.0, rounding);
	relief *= mix(0.70, 1.0, rounding);
	if (u >= 0.0) {
		return vec3(EDGE_X + u, y, front_z + relief);
	}
	float theta = -u / FOLD_SPAN * FOLD_ANGLE;
	vec3 normal = normalize(vec3(-sin(theta) / FOLD_RADIUS, 0.0, cos(theta) / front_z));
	vec3 point = vec3(EDGE_X - FOLD_RADIUS * sin(theta), y, front_z * cos(theta)) + normal * relief;
	if (relief >= 0.0015) {
		float ht = front_z - 0.004;
		float bevel = min(0.008, ht * 0.90);
		float clearance = 0.00035;
		float side_push = max(0.0, point.x + 0.5 + clearance) / max(-normal.x, 0.00001);
		float front_push = max(0.0, ht + clearance - point.z) / max(normal.z, 0.00001);
		float bevel_push = max(0.0, 0.5 + ht - bevel + clearance + point.x - point.z) / max(-normal.x + normal.z, 0.00001);
		point += normal * min(side_push, min(front_push, bevel_push));
	}
	return point;
}

vec3 lens_centre(float u, float front_z) {
	return lens_point(u, front_z, 0.0, 0.0045);
}

vec2 project_point(vec3 p, mat4 projection, float aspect) {
	vec4 clip = projection * vec4(p, 1.0);
	return clip.xy / max(clip.w, 0.00001) * vec2(aspect, 1.0);
}

vec4 project_edges(float u, float front_z, mat4 modelview, mat4 projection, float aspect) {
	// These are the actual two exposed shoulders of the mesh profile.
	vec3 low = (modelview * vec4(lens_point(u, front_z, -0.010, 0.002), 1.0)).xyz;
	vec3 high = (modelview * vec4(lens_point(u, front_z, 0.010, 0.002), 1.0)).xyz;
	return vec4(project_point(low, projection, aspect), project_point(high, projection, aspect));
}

vec2 project_ridge(float u, float front_z, mat4 modelview, mat4 projection, float aspect) {
	vec3 ridge = (modelview * vec4(lens_point(u, front_z, 0.0, 0.0062), 1.0)).xyz;
	return project_point(ridge, projection, aspect);
}

void vertex() {
	float front_z = UV2.x * 0.5 + 0.004;
	vec3 centre_view = (MODELVIEW_MATRIX * vec4(lens_centre(0.0, front_z), 1.0)).xyz;
	vec3 toward_camera = abs(PROJECTION_MATRIX[3][3]) > 0.5 ? vec3(0.0, 0.0, 1.0) : normalize(-centre_view);
	vec3 local_view = normalize(transpose(mat3(MODELVIEW_MATRIX)) * toward_camera);
	facing = smoothstep(-0.04, 0.20, local_view.z);

	// The returning arm no longer exists, so project the complete retained
	// shape, including its side cap. Cutting at an estimated tangent leaves
	// uneven patches of glow when the actual cap remains visible.
	float start = FOLD_START_U;
	float fold_1 = APEX_U * 0.75;
	float fold_2 = APEX_U * 0.38;
	vec3 v0 = (MODELVIEW_MATRIX * vec4(lens_centre(start, front_z), 1.0)).xyz;
	vec3 v1 = (MODELVIEW_MATRIX * vec4(lens_centre(fold_1, front_z), 1.0)).xyz;
	vec3 v2 = (MODELVIEW_MATRIX * vec4(lens_centre(fold_2, front_z), 1.0)).xyz;
	vec3 v3 = centre_view;
	vec3 v4 = (MODELVIEW_MATRIX * vec4(lens_centre(FRONT_SPAN, front_z), 1.0)).xyz;
	float aspect = abs(PROJECTION_MATRIX[1][1] / PROJECTION_MATRIX[0][0]);
	vec2 p0 = project_point(v0, PROJECTION_MATRIX, aspect);
	vec2 p1 = project_point(v1, PROJECTION_MATRIX, aspect);
	vec2 p2 = project_point(v2, PROJECTION_MATRIX, aspect);
	vec2 p3 = project_point(v3, PROJECTION_MATRIX, aspect);
	vec2 p4 = project_point(v4, PROJECTION_MATRIX, aspect);
	edge_0 = project_edges(start, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	edge_1 = project_edges(fold_1, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	edge_2 = project_edges(fold_2, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	edge_3 = project_edges(0.0, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	edge_4 = project_edges(FRONT_SPAN - FRONT_CORNER_RADIUS, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	edge_5 = project_edges(FRONT_SPAN, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect);
	ridge_01 = vec4(project_ridge(start, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect),
		project_ridge(fold_1, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect));
	ridge_23 = vec4(project_ridge(fold_2, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect),
		project_ridge(0.0, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect));
	ridge_45 = vec4(project_ridge(FRONT_SPAN - FRONT_CORNER_RADIUS, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect),
		project_ridge(FRONT_SPAN, front_z, MODELVIEW_MATRIX, PROJECTION_MATRIX, aspect));

	float scale = length(MODELVIEW_MATRIX[0].xyz);
	vec4 centre_clip = PROJECTION_MATRIX * vec4(centre_view, 1.0);
	// At luminance 1.15 the halo has its original radius. Higher ranks emit a
	// subtly wider halo as well as a more intense one.
	radius = 0.0093 * (1.0 + 0.20 * (luminance - 1.15)) * scale * abs(PROJECTION_MATRIX[1][1]) / max(centre_clip.w, 0.00001);
	vec2 lo = min(min(min(p0, p1), min(p2, p3)), p4) - vec2(radius * 4.2);
	vec2 hi = max(max(max(p0, p1), max(p2, p3)), p4) + vec2(radius * 4.2);
	optical_position = mix(lo, hi, UV);

	// All quad vertices share the nearest depth of the source. Normal depth
	// testing still hides the effect behind unrelated foreground geometry.
	float near_z = max(max(max(v0.z, v1.z), max(v2.z, v3.z)), v4.z) + 0.012 * scale;
	vec4 depth_clip = PROJECTION_MATRIX * vec4(0.0, 0.0, near_z, 1.0);
	POSITION = vec4(optical_position / vec2(aspect, 1.0) * depth_clip.w, depth_clip.z, depth_clip.w);
}

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.00000001), 0.0, 1.0);
	return length(p - (a + ab * t));
}

float cross2(vec2 a, vec2 b) {
	return a.x * b.y - a.y * b.x;
}

bool triangle_contains(vec2 p, vec2 a, vec2 b, vec2 c) {
	float area = cross2(b - a, c - a);
	if (abs(area) < 0.00000000001) {
		return false;
	}
	float d0 = cross2(b - a, p - a) * sign(area);
	float d1 = cross2(c - b, p - b) * sign(area);
	float d2 = cross2(a - c, p - c) * sign(area);
	return d0 >= 0.0 && d1 >= 0.0 && d2 >= 0.0;
}

float triangle_distance(vec2 p, vec2 a, vec2 b, vec2 c) {
	if (triangle_contains(p, a, b, c)) {
		return 0.0;
	}
	return min(min(segment_distance(p, a, b), segment_distance(p, b, c)), segment_distance(p, c, a));
}

float quad_distance(vec2 p, vec2 a, vec2 b, vec2 c, vec2 d) {
	// Distance to the projected surface, including its entire interior.
	// Taking the minimum across all such surfaces is their true union,
	// rather than a fictitious centreline or simple flat perimeter.
	if (triangle_contains(p, a, b, c) || triangle_contains(p, a, c, d)) {
		return 0.0;
	}
	return min(min(segment_distance(p, a, b), segment_distance(p, b, c)),
		min(segment_distance(p, c, d), segment_distance(p, d, a)));
}

void fragment() {
	// Calculate the distance to the union of the projected lens surfaces.
	// The raised ridge is included: projecting only the two shoulders
	// loses part of the actual band silhouette at the curved side.
	vec2 ridges[6];
	ridges[0] = ridge_01.xy;
	ridges[1] = ridge_01.zw;
	ridges[2] = ridge_23.xy;
	ridges[3] = ridge_23.zw;
	ridges[4] = ridge_45.xy;
	ridges[5] = ridge_45.zw;
	vec2 verts[12];
	verts[0] = edge_0.xy;
	verts[1] = edge_1.xy;
	verts[2] = edge_2.xy;
	verts[3] = edge_3.xy;
	verts[4] = edge_4.xy;
	verts[5] = edge_5.xy;
	verts[6] = edge_5.zw;
	verts[7] = edge_4.zw;
	verts[8] = edge_3.zw;
	verts[9] = edge_2.zw;
	verts[10] = edge_1.zw;
	verts[11] = edge_0.zw;
	float surface_distance = min(triangle_distance(optical_position, verts[0], ridges[0], verts[11]),
		triangle_distance(optical_position, verts[5], ridges[5], verts[6]));
	for (int i = 0; i < 5; i++) {
		float lower = quad_distance(optical_position, verts[i], verts[i + 1], ridges[i + 1], ridges[i]);
		float upper = quad_distance(optical_position, ridges[i], ridges[i + 1], verts[10 - i], verts[11 - i]);
		surface_distance = min(surface_distance, min(lower, upper));
	}
	bool inside = surface_distance <= 0.0000001;
	// Retain a softly translucent lens interior, using the shoulder
	// boundary only for interior alpha. The exterior uses the full surface
	// union above, and all caps and long sides share the same falloff.
	float outline_distance = 1e5;
	for (int i = 0; i < 12; i++) {
		vec2 a = verts[i];
		vec2 b = verts[(i + 1) % 12];
		outline_distance = min(outline_distance, segment_distance(optical_position, a, b));
	}
	float edge_distance = outline_distance / max(radius, 0.000001);
	float d = surface_distance / max(radius, 0.000001);
	// Discard all pixels beyond the optical falloff; the quad is invisible.
	if (d >= 2.45 || facing <= 0.0) {
		discard;
	}
	float near_scatter = exp(-d * d * 1.8);
	float far_scatter = exp(-d * d * 0.73);
	float tail = 1.0 - smoothstep(1.7, 2.45, d);
	// Keep a little translucent colour over the solid interior, never a
	// cutout, so the cap cannot develop a dark hole. Reveal the lens core
	// gradually instead of flattening it with an opaque plane.
	float inside_opacity = inside ? mix(1.0, 0.36, smoothstep(0.0, 0.9, edge_distance)) : 1.0;
	vec3 hot_tint = pow(tint.rgb, vec3(0.40));
	#ifdef SPEED_SOCKET_ADDITIVE
	// Add light around the silhouette while preserving the saturated lens core.
	ALBEDO = mix(tint.rgb, hot_tint, 0.18 + near_scatter * 0.40);
	float outer = (near_scatter * 0.32 + far_scatter * 0.24) * tail;
	float core_guard = inside ? 0.18 : 1.0;
	ALPHA = clamp(outer * core_guard * luminance * facing, 0.0, 0.58);
	#else
	ALBEDO = mix(tint.rgb, hot_tint, 0.13 + near_scatter * 0.67);
	ALPHA = clamp((near_scatter * 0.56 + far_scatter * 0.25) * tail * inside_opacity * luminance * facing * 0.88, 0.0, 0.76);
	#endif
}
