shader_type canvas_item;
render_mode unshaded;

uniform sampler2D occlusion_texture : filter_linear, repeat_disable;
uniform vec4 occlusion_rect;
uniform bool correct_tree_edge = false;
uniform bool split_cloud = false;
uniform sampler2D cloud_texture : source_color, filter_linear, repeat_disable;
uniform vec4 cloud_rect;
uniform float cloud_age;
uniform float left_drift;

varying vec2 scene_position;

void vertex() {
	scene_position = VERTEX;
}

bool in_texture(vec2 uv) {
	return all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)));
}

float cloud_joint(vec2 uv) {
	float y = uv.y * 196.0;
	float cut = 340.0;
	if (y >= 125.0) {
		cut = 195.0;
	} else if (y >= 100.0) {
		cut = 287.5 - (y - 100.0) * 3.7;
	} else if (y >= 65.0) {
		cut -= (y - 65.0) * 1.5;
	}
	return uv.x * 714.0 - cut;
}

vec4 split_cloud_color(vec2 uv) {
	vec4 right = in_texture(uv) ? texture(cloud_texture, uv) : vec4(0.0);
	float joint = cloud_joint(uv);
	float feather = smoothstep(7.0, 25.0, abs(joint));
	if (cloud_age < 17.0) {
		float pinch = smoothstep(2.0, 15.0, cloud_age);
		float gap = smoothstep(9.0, 17.0, cloud_age);
		float x = uv.x * 714.0 - 195.0;
		float y = uv.y * 196.0;
		float neck = abs(y - (145.0 - 0.055 * x));
		float half_width = 28.0 - 25.0 * pinch;
		float taper = exp(-pow(abs(x) / 36.0, 2.0)) * smoothstep(108.0, 126.0, y);
		float pinch_mask = 1.0 - taper * (1.0 - smoothstep(half_width - 4.0, half_width + 4.0, half_width * 2.0 - neck));
		right.a *= mix(1.0, pinch_mask, pinch * (1.0 - smoothstep(12.0, 17.0, cloud_age)));
		right.a *= mix(1.0, feather, gap);
		return right;
	}

	right.a *= joint >= 0.0 ? feather : 0.0;
	vec2 left_uv = uv + vec2(left_drift / cloud_rect.z, 0.0);
	vec4 left = in_texture(left_uv) ? texture(cloud_texture, left_uv) : vec4(0.0);
	float left_joint = cloud_joint(left_uv);
	left.a *= left_joint < 0.0 ? smoothstep(7.0, 25.0, -left_joint) : 0.0;
	float alpha = right.a + left.a * (1.0 - right.a);
	vec3 rgb = (right.rgb * right.a + left.rgb * left.a * (1.0 - right.a)) / max(alpha, 0.0001);
	return vec4(rgb, alpha);
}

vec2 tree_mask_uv(vec2 uv) {
	vec2 mask_size = vec2(textureSize(occlusion_texture, 0));
	vec2 pixel = uv * mask_size;
	// Follow the tree silhouette where the mask cuts inside the trunk above the roots.
	if (pixel.x > 340.0 && pixel.x < 430.0 && pixel.y > 588.0 && pixel.y < 664.0) {
		float extension = mix(27.0, 43.0, smoothstep(614.0, 635.0, pixel.y));
		extension *= smoothstep(588.0, 614.0, pixel.y);
		extension *= 1.0 - smoothstep(642.0, 664.0, pixel.y);
		uv.x -= extension / mask_size.x;
	}
	return uv;
}

void fragment() {
	if (split_cloud) {
		COLOR *= split_cloud_color((scene_position - cloud_rect.xy) / cloud_rect.zw);
	}
	vec2 mask_uv = (scene_position - occlusion_rect.xy) / occlusion_rect.zw;
	if (in_texture(mask_uv)) {
		if (correct_tree_edge) {
			mask_uv = tree_mask_uv(mask_uv);
		}
		COLOR.a *= 1.0 - texture(occlusion_texture, mask_uv).a;
	}
}
