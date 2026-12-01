shader_type spatial;

uniform float wave_width : hint_range(0.05, 2.0) = 0.25;
uniform float wave_speed : hint_range(0.0, 2.0) = 0.2;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float phase = (world_position.y + world_position.x * 0.35) * wave_width - TIME * wave_speed;
	vec3 rainbow = 0.5 + 0.5 * cos(TAU * (phase + vec3(0.0, 0.333333, 0.666667)));
	ALBEDO = rainbow;
	ROUGHNESS = 0.65;
}
