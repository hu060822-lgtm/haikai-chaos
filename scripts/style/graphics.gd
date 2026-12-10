class_name Graphics
## C16 畫面世代升級: the renderer is Forward+ now, and this is what it is for. A quality
## level (Settings.gfx) turns on, over each map's own WorldEnvironment and sun:
##
##   低     the old look (what the Compatibility renderer drew): fog, filmic, a little glow
##   中     + ambient occlusion, volumetric fog (light shafts through the haze), FXAA,
##           soft shadows
##   高     + real-time global illumination (SDFGI: light bounces off the concrete and
##           tints the room), screen-space indirect light, reflections, TAA, bloom
##   極致   + finer GI, bigger shadow maps, more shadow splits, MSAA
##
## Each map keeps its own palette: the volumetric fog takes the map's fog colour, and its
## density follows the map's fog. Under the Compatibility renderer (an old GPU: launch
## with --rendering-method gl_compatibility) the extras are simply ignored.
## The first-person gun's own viewport never gets these (Player._weapon_view).

const LEVELS := ["低", "中", "高", "極致"]
const INFO := [
	"最省效能：和以前一樣的畫面",
	"環境光遮蔽、體積霧光束、柔和陰影",
	"即時全域光照（光會在牆面間反彈）、反射、TAA 抗鋸齒",
	"更細的全域光照、更大的陰影貼圖，需要好的顯示卡",
]
const LOW := 0
const MEDIUM := 1
const HIGH := 2
const ULTRA := 3


## Is this the Forward+ renderer (the one that draws all of it)?
static func full_renderer() -> bool:
	return str(ProjectSettings.get_setting("rendering/renderer/rendering_method", "")) == "forward_plus" \
		and RenderingServer.get_rendering_device() != null


## Apply the level to everything under `root` (a map) and to the main viewport.
static func apply(root: Node, level := -1) -> void:
	if level < 0:
		level = Settings.gfx
	# The old print looks are flat on purpose: they keep the plain light.
	if Settings.look != Faultprint.COUNTERFORM:
		level = LOW
	for we in root.find_children("*", "WorldEnvironment", true, false):
		var env := (we as WorldEnvironment).environment
		if env != null:
			environment(env, level)
	for sun in root.find_children("*", "DirectionalLight3D", true, false):
		light(sun as DirectionalLight3D, level)
	viewport(root.get_viewport(), level)
	shadows(level)


## Remember the map's own numbers once, so levels can be switched back and forth.
static func _base(env: Environment) -> Dictionary:
	if not env.has_meta("gfx_base"):
		env.set_meta("gfx_base", {"ambient": env.ambient_light_energy, "fog": env.fog_density,
			"glow": env.glow_intensity, "bloom": env.glow_bloom, "exposure": env.tonemap_exposure,
			"contrast": env.adjustment_contrast if env.adjustment_enabled else 1.0,
			"saturation": env.adjustment_saturation if env.adjustment_enabled else 1.0,
			"adjust": env.adjustment_enabled})
	return env.get_meta("gfx_base")


static func environment(env: Environment, level: int) -> void:
	var b := _base(env)
	var fog_color: Color = env.fog_light_color
	# Ambient occlusion: contact shadows where walls meet floors, under props.
	env.ssao_enabled = level >= MEDIUM
	env.ssao_radius = 1.4
	env.ssao_intensity = 2.2
	env.ssao_power = 1.6
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	# Volumetric fog: the haze the sun cuts shafts through.
	env.volumetric_fog_enabled = level >= MEDIUM
	env.volumetric_fog_density = clampf(float(b.fog) * 5.5, 0.016, 0.03)
	env.volumetric_fog_albedo = fog_color.lerp(Color.WHITE, 0.35)
	env.volumetric_fog_emission = fog_color.darkened(0.85)
	env.volumetric_fog_emission_energy = 0.4
	env.volumetric_fog_anisotropy = 0.7
	env.volumetric_fog_length = 70.0 if level < ULTRA else 110.0
	env.volumetric_fog_detail_spread = 2.0
	env.volumetric_fog_gi_inject = 0.6 if level >= HIGH else 0.0
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.15
	env.volumetric_fog_temporal_reprojection_enabled = true
	env.volumetric_fog_temporal_reprojection_amount = 0.85
	# The depth fog stays, thinner where the volume takes over.
	env.fog_density = float(b.fog) * (0.55 if level >= MEDIUM else 1.0)
	# Global illumination: light bounces off the concrete, a red container tints the
	# ground next to it, a sunlit floor lights the ceiling above it.
	env.sdfgi_enabled = level >= HIGH
	env.sdfgi_use_occlusion = true
	env.sdfgi_read_sky_light = true
	env.sdfgi_bounce_feedback = 0.45
	env.sdfgi_cascades = 4 if level < ULTRA else 6
	env.sdfgi_min_cell_size = 0.25 if level < ULTRA else 0.15
	env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	env.sdfgi_energy = 1.0
	env.sdfgi_normal_bias = 1.1
	env.sdfgi_probe_bias = 1.1
	# With GI doing the bouncing, the flat sky ambient comes down.
	env.ambient_light_energy = float(b.ambient) * (0.55 if level >= HIGH else 1.0)
	env.ssil_enabled = level >= HIGH
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.8
	env.ssil_sharpness = 0.9
	env.ssr_enabled = level >= HIGH
	env.ssr_max_steps = 48 if level < ULTRA else 96
	env.ssr_fade_in = 0.15
	env.ssr_fade_out = 2.0
	env.ssr_depth_tolerance = 0.3
	# Glow and grade: a touch more bloom on hot things, a filmic punch.
	env.glow_enabled = true
	env.glow_intensity = float(b.glow) * (1.0 if level == LOW else 1.25)
	env.glow_bloom = float(b.bloom) + (0.0 if level == LOW else 0.06)
	env.adjustment_enabled = bool(b.adjust) or level >= MEDIUM
	env.adjustment_contrast = float(b.contrast) * (1.0 if level == LOW else 1.1)
	env.adjustment_saturation = float(b.saturation) * (1.0 if level == LOW else 1.04)
	env.tonemap_exposure = float(b.exposure) * (1.0 if level < HIGH else 1.06)


static func light(sun: DirectionalLight3D, level: int) -> void:
	if not sun.has_meta("gfx_base"):
		sun.set_meta("gfx_base", {"blur": sun.shadow_blur, "fog": sun.light_volumetric_fog_energy})
	var b: Dictionary = sun.get_meta("gfx_base")
	if not sun.shadow_enabled:
		# The fill lights: no shafts from them.
		sun.light_volumetric_fog_energy = 0.0
		return
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if level >= HIGH else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0 if level < ULTRA else 160.0
	sun.shadow_blur = float(b.blur) * (1.0 if level == LOW else 1.4)
	sun.light_volumetric_fog_energy = 2.6 if level >= MEDIUM else float(b.fog)
	sun.light_angular_distance = 0.0 if level == LOW else 0.6


static func viewport(vp: Viewport, level: int) -> void:
	if vp == null:
		return
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if level == MEDIUM else Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = level >= HIGH and full_renderer()
	vp.msaa_3d = Viewport.MSAA_4X if level == ULTRA else Viewport.MSAA_2X
	vp.use_debanding = level >= MEDIUM


static func shadows(level: int) -> void:
	var soft: RenderingServer.ShadowQuality = [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW,
		RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, RenderingServer.SHADOW_QUALITY_SOFT_HIGH][level]
	RenderingServer.directional_soft_shadow_filter_set_quality(soft)
	RenderingServer.positional_soft_shadow_filter_set_quality(soft)
	RenderingServer.directional_shadow_atlas_set_size(8192 if level == ULTRA else 4096, true)
	if full_renderer():
		RenderingServer.environment_set_volumetric_fog_volume_size(64 if level < ULTRA else 128, 64 if level < ULTRA else 96)
		RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_32 if level < ULTRA else RenderingServer.ENV_SDFGI_RAY_COUNT_64)
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM if level < ULTRA else RenderingServer.ENV_SSAO_QUALITY_HIGH, true, 0.5, 2, 50, 300)
