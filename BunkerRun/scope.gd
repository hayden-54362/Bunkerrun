extends Node3D

# A magnified optic: a second camera draws the view shown in the eyepiece

const B = preload("res://build.gd")
const FOV = 14.0
const EYE_RANGE = 0.45

var view: SubViewport
var cam: Camera3D
var lens: MeshInstance3D


func _ready():
	view = SubViewport.new()
	view.size = Vector2i(384, 384)
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(view)
	cam = Camera3D.new()
	cam.fov = FOV
	cam.near = 0.3
	view.add_child(cam)
	cam.current = true

	var shader = Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded;
uniform sampler2D picture : source_color;
uniform bool live = false;
void fragment() {
	float d = distance(UV, vec2(0.5));
	if (d > 0.5) discard;
	vec3 c = live ? texture(picture, UV).rgb : vec3(0.02, 0.04, 0.05);
	bool cross = (abs(UV.x - 0.5) < 0.004 || abs(UV.y - 0.5) < 0.004) && d > 0.02;
	ALBEDO = (cross || d > 0.47) ? vec3(0.0) : c;
}
"""
	var glass = ShaderMaterial.new()
	glass.shader = shader
	glass.set_shader_parameter("picture", view.get_texture())
	var quad = QuadMesh.new()
	quad.size = Vector2(0.056, 0.056)
	lens = B.mesh(self, quad, Vector3(0, 0, 0.111), glass)


func _process(_delta):
	cam.global_transform = Transform3D(global_transform.basis.orthonormalized(), to_global(Vector3(0, 0, -0.15)))
	# Only pay for the second picture while an eye is near the eyepiece
	var eye = get_viewport().get_camera_3d()
	var live = eye != null and is_visible_in_tree() and eye.global_position.distance_to(lens.global_position) < EYE_RANGE
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_DISABLED
	lens.material_override.set_shader_parameter("live", live)
