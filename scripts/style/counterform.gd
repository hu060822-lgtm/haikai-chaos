class_name Counterform
## COUNTERFORM INDUSTRIAL: the game's official art style (art direction v1.0).
## "Believable industrial materials in an unbelievable world": concrete, painted and
## oxidised metal and polymer that look heavy and real, in spaces that break the rules.
## The surrealism comes from space, scale and composition, never from glow or filters.
##
## Everything visual goes through here (Faultprint forwards to it in this look):
##   Counterform.material("concrete", Counterform.BONE_CONCRETE)   # a world surface
##   Counterform.world(color)        # the old ink colours, mapped to a material class
##   Counterform.gun(color, kind)    # held guns: tighter, more metallic, object-space
##   Counterform.environment(parent) # sky, sun, fill light, fog, tone mapping
##   Counterform.vista(parent, ...)  # the surreal backdrop: floating mass, endless frames
##   Counterform.glazing(parent, w, h, pos, yaw)  # a framed window (dark interior, clear panes)
## Material classes: concrete, concrete_dark, paint, oxide, anodized, phosphate, bare, polymer,
## rubber, lens, glass; for map art also panel, corrugated, asphalt, wood, grating.

# --- Palette (art direction §4; starting values, maps may shift them) --------------------
const BONE_CONCRETE := Color("#D0C7B8")   # 骨灰混凝土: the main surface
const GRAPHITE := Color("#34383B")        # 機械石墨: machinery, frames, UI panels
const OXIDE_ORANGE := Color("#A65339")    # 氧化赭橙: identity colour, used sparingly
const GREEN_GREY := Color("#777D77")      # 灰綠工業漆: industrial paint
const DUST_WHITE := Color("#E9E4D9")      # 粉塵白: light paint, UI text
const SULFUR := Color("#D9C75B")          # 警示硫黃: information only
# Derived (same logic, other values)
const CONCRETE_MID := Color("#B4AB9C")
const CONCRETE_DARK := Color("#8C857A")
const GRAPHITE_DEEP := Color("#24272A")
const OXIDE_RUST := Color("#6E3A28")
const STEEL := Color("#5D6163")
const BARE_STEEL := Color("#A3A5A3")
const BRASS := Color("#A88B55")
const POLYMER_TAN := Color("#7E6A52")

static var _cache := {}
static var _tex := {}


# --- Materials -------------------------------------------------------------------------

## A world material of `kind` in `color`. World surfaces are mapped in world space
## (triplanar), so big blocks never stretch a texture and pieces line up.
static func material(kind: String, color: Color, world_space := true, glow := Color.BLACK) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s" % [kind, color.to_html(), world_space, glow.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world_space
	m.uv1_triplanar_sharpness = 4.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	match kind:
		"concrete", "concrete_dark":
			# Board-formed concrete: soft colour drift, formwork seams and tie holes every
			# 3 m, fine pores in the normal map. Rough, never shiny.
			m.albedo_texture = _concrete_albedo()
			m.normal_enabled = true
			m.normal_texture = _concrete_normal()
			m.normal_scale = 0.55
			m.roughness = 0.92
			m.roughness_texture = _grain()
			m.uv1_scale = Vector3.ONE / 3.0 if world_space else Vector3.ONE
		"paint":
			# Painted steel: semi-matte paint, faint orange-peel and grime (world only: guns
			# are kept clean and precise, §6.3).
			m.albedo_texture = _grime() if world_space else null
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.18
			m.roughness = 0.58
			m.metallic = 0.08
			m.uv1_scale = Vector3.ONE / 2.0 if world_space else Vector3.ONE * 2.0
		"oxide":
			m.albedo_texture = _rust() if world_space else _grime()
			m.normal_enabled = true
			m.normal_texture = _concrete_normal()
			m.normal_scale = 0.7
			m.roughness = 0.86
			m.metallic = 0.35
			m.uv1_scale = Vector3.ONE / 2.0 if world_space else Vector3.ONE * 3.0
		"anodized":
			# Black anodised aluminium / blued steel on guns: dark, a soft sheen on edges.
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.12
			m.roughness = 0.4
			m.metallic = 0.55
			m.metallic_specular = 0.5
			m.uv1_scale = Vector3.ONE * 3.0
		"phosphate":
			# Parkerised steel: grey, dry, a little metallic.
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.14
			m.roughness = 0.58
			m.metallic = 0.5
			m.uv1_scale = Vector3.ONE * 4.0
		"bare":
			m.albedo_texture = _brushed()
			m.metallic = 0.9
			m.roughness = 0.34
			m.metallic_specular = 0.6
			m.uv1_scale = Vector3.ONE if world_space else Vector3.ONE * 4.0
		"polymer":
			m.albedo_texture = _grime() if world_space else null
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.35 if world_space else 0.16
			m.roughness = 0.74
			m.metallic = 0.0
			m.uv1_scale = Vector3.ONE * 6.0
		"rubber":
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.6
			m.roughness = 0.93
			m.metallic = 0.0
			m.uv1_scale = Vector3.ONE * 10.0
		"lens":
			# Coated optics seen from outside: a dark mirror with a coloured sheen.
			m.roughness = 0.04
			m.metallic = 0.85
			m.metallic_specular = 0.9
		"panel":
			# Factory-finished panels and epoxy floor paint (C14): clean, even, semi-matte.
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.12
			m.roughness = 0.72
			m.metallic = 0.0
			m.uv1_scale = Vector3.ONE / 2.0
		"corrugated":
			# Profiled sheet cladding (C14 map art): ribs every 0.2 m in the normal map,
			# faint rust runs and grime in the colour. Vertical ribs on any wall face.
			m.albedo_texture = _sheet_albedo()
			m.normal_enabled = true
			m.normal_texture = _sheet_normal()
			m.normal_scale = 1.0
			m.roughness = 0.62
			m.metallic = 0.2
			m.uv1_scale = Vector3.ONE / 2.4
		"asphalt":
			# Yard paving: dark, fine aggregate, worn patches. Never shiny.
			m.albedo_texture = _asphalt()
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.5
			m.roughness = 0.95
			m.uv1_scale = Vector3.ONE / 4.0
		"wood":
			# Rough-sawn timber: crates, pallets, the yard's sleepers. Grain along x.
			m.albedo_texture = _wood()
			m.normal_enabled = true
			m.normal_texture = _fine_normal()
			m.normal_scale = 0.4
			m.roughness = 0.88
			m.uv1_scale = Vector3.ONE / 1.5
		"grating":
			# Open steel floor grating, read from its normal map (it stays solid).
			m.albedo_texture = _grating()
			m.normal_enabled = true
			m.normal_texture = _grating_normal()
			m.normal_scale = 1.2
			m.roughness = 0.6
			m.metallic = 0.6
			m.uv1_scale = Vector3.ONE / 0.6
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(color, 0.28)
			m.roughness = 0.08
			m.metallic = 0.3
			m.metallic_specular = 0.8
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
		m.emission_energy_multiplier = 1.4
	_cache[key] = m
	return m


## The world's old ink colours, mapped to Counterform material classes. Anything else
## (info colours on bots, one-off colours) becomes painted metal in that colour.
static func world(color: Color, glow := Color.BLACK) -> StandardMaterial3D:
	var pair := _world_map(color)
	return material(pair[0], pair[1], true, glow)


static func _world_map(c: Color) -> Array:
	match c.to_html(false):
		"aaa69c": return ["concrete", CONCRETE_MID]          # CONCRETE
		"e7e0d2": return ["concrete", BONE_CONCRETE]         # BONE
		"c9c3b6": return ["concrete", Color("#C3BAAA")]      # DUST
		"6e6c66": return ["concrete_dark", CONCRETE_DARK]    # SLATE
		"202124": return ["paint", GRAPHITE_DEEP]            # CARBON
		"3b3d41": return ["paint", GRAPHITE]                 # GRAPHITE
		"f05a35": return ["paint", OXIDE_ORANGE]             # ORANGE: routes, danger
		"b5523a": return ["oxide", OXIDE_RUST]               # OXIDE
		"37a6a0": return ["paint", GREEN_GREY]               # TEAL: wayfinding
		"24706c": return ["paint", Color("#565C57")]         # DEEP_TEAL
		"d6b64a": return ["paint", SULFUR]                   # YELLOW: information
		"a88a35": return ["paint", Color("#A99A4B")]         # OCHRE
		"c08a5c": return ["polymer", POLYMER_TAN]            # KRAFT
	return ["paint", c]


## Held guns: tighter machining. Kind is the part's old texture name; colour picks the
## finish (parkerised steel, black anodising, polymer, cerakote, brass, bare steel).
static func gun(color: Color, kind := "panel", glow := Color.BLACK) -> StandardMaterial3D:
	var pair := _gun_map(color, kind)
	# Glow on a gun is a small cue (a tracer tip, a hot coil), never a light source.
	return material(pair[0], pair[1], false, glow * 0.5)


static func _gun_map(c: Color, kind: String) -> Array:
	match kind:
		"wood":
			return ["polymer", POLYMER_TAN if c.to_html(false) == "c08a5c" else c]
		"brass":
			return ["bare", BRASS]
		"pipe":
			return ["bare", BARE_STEEL]
		"grate":
			return ["bare", STEEL.darkened(0.3)]
		"rust_metal":
			return ["oxide", OXIDE_RUST]
	match c.to_html(false):
		"aaa69c": return ["paint", STEEL]                    # steel parts: parkerised
		"3b3d41": return ["paint", Color("#2C2F31")]         # black anodised
		"202124": return ["polymer", Color("#1E2022")]       # grips, stocks
		"c08a5c": return ["polymer", POLYMER_TAN]
		"b5523a", "f05a35": return ["paint", OXIDE_ORANGE]   # cerakote accents
		"c9c3b6": return ["bare", BARE_STEEL]
		"37a6a0", "24706c": return ["paint", GREEN_GREY]
		"e7e0d2": return ["paint", DUST_WHITE]
		"d6b64a": return ["paint", SULFUR]
		"6e6c66": return ["paint", Color("#4A4E50")]
	# Anything else (HAIKAI's one-off reds, blues, pinks, tints over 1.0): the nearest
	# finish in the gun palette, so no part comes out a colour the art direction lacks.
	var clamped := Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))
	var best: Array = GUN_PALETTE[0]
	var best_d := INF
	for entry: Array in GUN_PALETTE:
		var e: Color = entry[1]
		var d := Vector3(clamped.r - e.r, clamped.g - e.g, clamped.b - e.b) * Vector3(1.0, 1.3, 0.8)
		if d.length_squared() < best_d:
			best_d = d.length_squared()
			best = entry
	return best


## Finishes a held gun can be in, for colours with no finish of their own.
const GUN_PALETTE := [
	["polymer", Color("#1E2022")], ["paint", Color("#2C2F31")], ["paint", Color("#4A4E50")],
	["bare", Color("#A3A5A3")], ["polymer", Color("#7E6A52")], ["paint", Color("#B9AC92")],
	["paint", Color("#E9E4D9")], ["paint", Color("#A65339")], ["oxide", Color("#6E3A28")],
	["polymer", Color("#8E3A2C")], ["paint", Color("#777D77")], ["polymer", Color("#5C635D")],
	["paint", Color("#D9C75B")], ["bare", Color("#A88B55")], ["paint", Color("#5E6A70")],
]


# --- Procedural textures (made once, shared) ----------------------------------------------

## Generated textures are kept in user:// after the first run, so later loads skip the
## 1-2 s of noise work. Bump TEX_VERSION whenever a generator changes.
const TEX_VERSION := 2


static func _disk_path(key: String) -> String:
	return "user://texcache/cf_%s_v%d.png" % [key, TEX_VERSION]


static func _from_disk(key: String) -> ImageTexture:
	var path := _disk_path(key)
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null or img.is_empty():
		return null
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _to_disk(key: String, img: Image) -> void:
	DirAccess.make_dir_recursive_absolute("user://texcache")
	var copy := img.duplicate() as Image
	copy.clear_mipmaps()
	copy.save_png(_disk_path(key))

static func _noise(seed_v: int, freq: float, octaves := 4, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.noise_type = kind
	n.frequency = freq
	n.fractal_octaves = octaves
	return n


## Height field for 3 m of board-formed concrete: pores, soft drift, seams, tie holes.
static func _concrete_height() -> Image:
	if _tex.has("ch"):
		return _tex["ch"]
	var size := 512
	var pores := _noise(11, 0.09, 3, FastNoiseLite.TYPE_CELLULAR).get_seamless_image(size, size)
	var drift := _noise(12, 0.006, 3).get_seamless_image(size, size)
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var h := 0.6 + (drift.get_pixel(x, y).r - 0.5) * 0.25
			var p := pores.get_pixel(x, y).r
			h -= smoothstep(0.08, 0.0, p) * 0.18
			# Formwork boards every 0.75 m (a quarter tile) and a deeper seam at the tile edge.
			var by := y % (size / 4)
			if by < 2:
				h -= 0.12
			if y < 3 or x < 3:
				h -= 0.3
			# Tie holes: a 2 × 4 grid of small round pits.
			var cx := float(x % (size / 2)) - size / 4.0
			var cy := float(y % (size / 4)) - size / 8.0
			if cx * cx + cy * cy < 36.0:
				h -= 0.35
			img.set_pixel(x, y, Color(clampf(h, 0.0, 1.0), 0, 0))
	_tex["ch"] = img
	return img


static func _concrete_albedo() -> ImageTexture:
	if _tex.has("ca"):
		return _tex["ca"]
	var disk := _from_disk("ca")
	if disk != null:
		return disk
	var size := 512
	var h := _concrete_height()
	var stain := _noise(13, 0.01, 4).get_seamless_image(size, size)
	var grain := _noise(14, 0.35, 2).get_seamless_image(size, size)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 0.9 + (h.get_pixel(x, y).r - 0.6) * 0.35
			v += (grain.get_pixel(x, y).r - 0.5) * 0.06
			# Water stains run down from the board lines, warm and faint.
			var s := smoothstep(0.5, 0.9, stain.get_pixel(x, y).r) * (0.5 + 0.5 * float(y % 128) / 128.0)
			var c := Color(v, v * 0.985, v * 0.96).lerp(Color(v * 0.86, v * 0.81, v * 0.74), s * 0.3)
			img.set_pixel(x, y, c)
	img.generate_mipmaps()
	_to_disk("ca", img)
	var t := ImageTexture.create_from_image(img)
	_tex["ca"] = t
	return t


static func _concrete_normal() -> ImageTexture:
	if _tex.has("cn"):
		return _tex["cn"]
	var disk := _from_disk("cn")
	if disk != null:
		return disk
	var img := _concrete_height().duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(6.0)
	img.generate_mipmaps()
	_to_disk("cn", img)
	var t := ImageTexture.create_from_image(img)
	_tex["cn"] = t
	return t


static func _grain() -> ImageTexture:
	if _tex.has("gr"):
		return _tex["gr"]
	var disk := _from_disk("gr")
	if disk != null:
		return disk
	var img := _noise(21, 0.05, 3).get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGB8)
	img.adjust_bcs(1.0, 0.4, 1.0)
	# Roughness multiplies: keep it between 0.85 and 1 so concrete never looks wet.
	for y in img.get_height():
		for x in img.get_width():
			var g := 0.85 + img.get_pixel(x, y).r * 0.15
			img.set_pixel(x, y, Color(g, g, g))
	img.generate_mipmaps()
	_to_disk("gr", img)
	var t := ImageTexture.create_from_image(img)
	_tex["gr"] = t
	return t


## Faint grime for paint and polymer: mostly white (it multiplies the colour).
static func _grime() -> ImageTexture:
	if _tex.has("gm"):
		return _tex["gm"]
	var disk := _from_disk("gm")
	if disk != null:
		return disk
	var size := 256
	var n := _noise(31, 0.02, 4).get_seamless_image(size, size)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 1.0 - smoothstep(0.5, 0.85, n.get_pixel(x, y).r) * 0.22
			img.set_pixel(x, y, Color(v, v * 0.99, v * 0.97))
	img.generate_mipmaps()
	_to_disk("gm", img)
	var t := ImageTexture.create_from_image(img)
	_tex["gm"] = t
	return t


static func _fine_normal() -> ImageTexture:
	if _tex.has("fn"):
		return _tex["fn"]
	var disk := _from_disk("fn")
	if disk != null:
		return disk
	var img := _noise(41, 0.12, 2).get_seamless_image(256, 256)
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(2.0)
	img.generate_mipmaps()
	_to_disk("fn", img)
	var t := ImageTexture.create_from_image(img)
	_tex["fn"] = t
	return t


## Oxide: patches of darker and redder rust over the colour.
static func _rust() -> ImageTexture:
	if _tex.has("rs"):
		return _tex["rs"]
	var disk := _from_disk("rs")
	if disk != null:
		return disk
	var size := 256
	var a := _noise(51, 0.03, 5).get_seamless_image(size, size)
	var b := _noise(52, 0.15, 2).get_seamless_image(size, size)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var p := a.get_pixel(x, y).r
			var q := b.get_pixel(x, y).r
			var c := Color(1, 1, 1).lerp(Color(1.12, 0.96, 0.85), smoothstep(0.4, 0.8, p))
			c = c.lerp(Color(0.72, 0.68, 0.66), smoothstep(0.75, 0.95, q) * 0.4)
			img.set_pixel(x, y, c.clamp())
	img.generate_mipmaps()
	_to_disk("rs", img)
	var t := ImageTexture.create_from_image(img)
	_tex["rs"] = t
	return t


## Brushed metal: fine streaks along one axis.
static func _brushed() -> ImageTexture:
	if _tex.has("br"):
		return _tex["br"]
	var disk := _from_disk("br")
	if disk != null:
		return disk
	var size := 256
	var n := _noise(61, 0.5, 2).get_seamless_image(size, 4)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 0.88 + n.get_pixel(x, y % 4).r * 0.12
			img.set_pixel(x, y, Color(v, v, v))
	img.generate_mipmaps()
	_to_disk("br", img)
	var t := ImageTexture.create_from_image(img)
	_tex["br"] = t
	return t


## Profiled sheet: one tile is 2.4 m, twelve ribs, a lap seam at the top.
static func _sheet_height() -> Image:
	if _tex.has("shh"):
		return _tex["shh"]
	var size := 256
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			var u := float(x) / size * 12.0
			var f := fposmod(u, 1.0)
			# A trapezoid rib: flat crown, sloped sides, flat pan.
			var h := clampf(1.0 - absf(f - 0.5) * 4.0 + 0.6, 0.0, 1.0)
			if y < 3:
				h *= 0.6
			img.set_pixel(x, y, Color(h * 0.8 + 0.1, 0, 0))
	_tex["shh"] = img
	return img


static func _sheet_albedo() -> ImageTexture:
	if _tex.has("sha"):
		return _tex["sha"]
	var disk := _from_disk("sha")
	if disk != null:
		return disk
	var size := 256
	var runs := _noise(71, 0.03, 3).get_seamless_image(size, size)
	var grime := _noise(72, 0.012, 4).get_seamless_image(size, size)
	var h := _sheet_height()
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			# Rust runs hang down from the lap seam: stretched noise, strongest at the top.
			var r := smoothstep(0.62, 0.9, runs.get_pixel(x, (y / 8) % size).r) * (1.0 - float(y) / size * 0.7)
			var g := smoothstep(0.5, 0.95, grime.get_pixel(x, y).r) * 0.07
			var v := 0.94 + (h.get_pixel(x, y).r - 0.5) * 0.1 - g
			var c := Color(v, v * 0.99, v * 0.97).lerp(Color(0.78, 0.6, 0.48), r * 0.35)
			img.set_pixel(x, y, c.clamp())
	img.generate_mipmaps()
	_to_disk("sha", img)
	var t := ImageTexture.create_from_image(img)
	_tex["sha"] = t
	return t


static func _sheet_normal() -> ImageTexture:
	if _tex.has("shn"):
		return _tex["shn"]
	var disk := _from_disk("shn")
	if disk != null:
		return disk
	var img := _sheet_height().duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(3.0)
	img.generate_mipmaps()
	_to_disk("shn", img)
	var t := ImageTexture.create_from_image(img)
	_tex["shn"] = t
	return t


static func _asphalt() -> ImageTexture:
	if _tex.has("as"):
		return _tex["as"]
	var disk := _from_disk("as")
	if disk != null:
		return disk
	var size := 512
	var grit := _noise(81, 0.45, 2).get_seamless_image(size, size)
	var patch := _noise(82, 0.008, 4).get_seamless_image(size, size)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var v := 0.92 + (grit.get_pixel(x, y).r - 0.5) * 0.22
			# Worn, paler patches and darker repairs.
			var p := patch.get_pixel(x, y).r
			v += smoothstep(0.6, 0.85, p) * 0.12 - smoothstep(0.35, 0.15, p) * 0.1
			img.set_pixel(x, y, Color(v, v * 0.99, v * 0.97).clamp())
	img.generate_mipmaps()
	_to_disk("as", img)
	var t := ImageTexture.create_from_image(img)
	_tex["as"] = t
	return t


static func _wood() -> ImageTexture:
	if _tex.has("wd"):
		return _tex["wd"]
	var disk := _from_disk("wd")
	if disk != null:
		return disk
	var size := 256
	var n := _noise(91, 0.05, 3).get_seamless_image(size, size)
	var img := Image.create(size, size, true, Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			# Grain: the noise stretched along x, boards every 0.25 tile.
			var g := n.get_pixel((x / 6) % size, y).r
			var v := 0.86 + sin(g * 40.0) * 0.06 + (g - 0.5) * 0.15
			if y % 64 < 2:
				v *= 0.6
			img.set_pixel(x, y, Color(v, v * 0.97, v * 0.93).clamp())
	img.generate_mipmaps()
	_to_disk("wd", img)
	var t := ImageTexture.create_from_image(img)
	_tex["wd"] = t
	return t


static func _grating_height() -> Image:
	if _tex.has("grh"):
		return _tex["grh"]
	var size := 128
	var img := Image.create(size, size, false, Image.FORMAT_L8)
	for y in size:
		for x in size:
			# Bearing bars every 1/8 tile one way, cross rods every 1/4 the other.
			var bar := x % 16 < 3
			var rod := y % 32 < 3
			img.set_pixel(x, y, Color(0.9 if bar else (0.75 if rod else 0.1), 0, 0))
	_tex["grh"] = img
	return img


static func _grating() -> ImageTexture:
	if _tex.has("gra"):
		return _tex["gra"]
	var disk := _from_disk("gra")
	if disk != null:
		return disk
	var h := _grating_height()
	var img := Image.create(h.get_width(), h.get_height(), true, Image.FORMAT_RGB8)
	for y in h.get_height():
		for x in h.get_width():
			var v := 0.25 + h.get_pixel(x, y).r * 0.8
			img.set_pixel(x, y, Color(v, v, v * 0.98).clamp())
	img.generate_mipmaps()
	_to_disk("gra", img)
	var t := ImageTexture.create_from_image(img)
	_tex["gra"] = t
	return t


static func _grating_normal() -> ImageTexture:
	if _tex.has("grn"):
		return _tex["grn"]
	var disk := _from_disk("grn")
	if disk != null:
		return disk
	var img := _grating_height().duplicate() as Image
	img.convert(Image.FORMAT_RGBA8)
	img.bump_map_to_normal_map(4.0)
	img.generate_mipmaps()
	_to_disk("grn", img)
	var t := ImageTexture.create_from_image(img)
	_tex["grn"] = t
	return t


# --- Light and air -------------------------------------------------------------------------

## Sky, sun and air for a Counterform map. `tint` shifts the sky and fog per map (each map
## may have its own environment colour, §4.1); materials and light logic stay the same.
static func environment(parent: Node, sun_angle := Vector3(-48.0, -36.0, 0.0), tint := Color("#C9C2B4")) -> DirectionalLight3D:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#7F8A8E")
	sky_mat.sky_horizon_color = tint
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = tint.darkened(0.35)
	sky_mat.ground_horizon_color = tint.darkened(0.08)
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.2
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 1.0
	env.ambient_light_energy = 0.45
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.72
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_light_color = tint
	env.fog_light_energy = 0.8
	env.fog_density = 0.0035
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new()
	we.environment = env
	parent.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = sun_angle
	sun.light_color = Color("#FFF0DA")
	sun.light_energy = 1.18
	sun.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 110.0
	sun.add_to_group("fp_sun")
	parent.add_child(sun)
	# A weak cool fill from the other side, so backlit faces keep their geometry (§9.1).
	var fill := DirectionalLight3D.new()
	fill.name = "Fill"
	fill.rotation_degrees = Vector3(-20.0, sun_angle.y + 160.0, 0.0)
	fill.light_color = Color("#B8C4CC")
	fill.light_energy = 0.28
	fill.shadow_enabled = false
	fill.light_specular = 0.0
	fill.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	parent.add_child(fill)
	return sun


# --- The surreal backdrop --------------------------------------------------------------------

## A representative Counterform vista around `centre` (outside the playable area, no
## collision): concrete masses hanging in the air, an inverted tower, a stair that climbs
## into nothing and turns over, steel frames that repeat into the fog, a tilted slab
## pierced by a frame. Real materials, impossible relationships (§2, §8).
static func vista(parent: Node3D, centre: Vector3, radius := 150.0) -> Node3D:
	var root := Node3D.new()
	root.name = "CounterformVista"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7041
	var conc := material("concrete", CONCRETE_MID)
	var conc_dark := material("concrete_dark", CONCRETE_DARK)
	var steel := material("paint", GRAPHITE)
	var oxide := material("paint", OXIDE_ORANGE)
	var glass_dark := material("lens", Color("#2A3236"))
	# 1. Floating monoliths: building-sized concrete slabs, some tilted, hanging in a ring.
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.2, 0.2)
		var r := radius * rng.randf_range(0.9, 1.4)
		var size := Vector3(rng.randf_range(14, 30), rng.randf_range(40, 90), rng.randf_range(12, 26))
		var pos := centre + Vector3(cos(a) * r, rng.randf_range(25, 70), sin(a) * r)
		var rot := Vector3(rng.randf_range(-12, 12), rng.randf_range(0, 90), rng.randf_range(-18, 18))
		_box(root, size, pos, rot, conc if i % 3 else conc_dark)
		# Windows / service slots on the face toward the centre: dark strips in graphite.
		for k in 4:
			var slot_y := pos.y - size.y * 0.35 + k * size.y * 0.22
			_box(root, Vector3(size.x * 0.7, 1.2, 0.6), Vector3(pos.x, slot_y, pos.z) - Vector3(cos(a), 0, sin(a)) * (size.z * 0.5),
				rot, steel if k % 2 else glass_dark)
	# 2. An inverted tower hanging from above the course: floors stacked downward.
	var top := centre + Vector3(-radius * 0.55, 120.0, -radius * 0.7)
	for f in 10:
		var w := 22.0 - f * 0.8
		_box(root, Vector3(w, 3.6, w), top - Vector3(0, f * 4.4, 0), Vector3(0, f * 3.0, 0), conc)
		# A storey of glass between the concrete floors, set back a little.
		_box(root, Vector3(w - 1.2, 1.0, w - 1.2), top - Vector3(0, f * 4.4 + 2.6, 0), Vector3(0, f * 3.0, 0), glass_dark)
		_box(root, Vector3(w + 0.6, 0.5, w + 0.6), top - Vector3(0, f * 4.4 + 2.0, 0), Vector3(0, f * 3.0, 0), steel)
	# 3. A stair that rises into the air, reaches a landing, and carries on upside down.
	var s0 := centre + Vector3(radius * 0.7, 2.0, radius * 0.1)
	for k in 26:
		_box(root, Vector3(6.0, 0.5, 1.6), s0 + Vector3(0, k * 1.1, -k * 1.5), Vector3.ZERO, conc)
	var landing := s0 + Vector3(0, 26 * 1.1, -26 * 1.5)
	_box(root, Vector3(8.0, 1.0, 8.0), landing, Vector3.ZERO, conc_dark)
	for k in 26:
		_box(root, Vector3(6.0, 0.5, 1.6), landing + Vector3(0, 6.0 + k * 1.1, -4.0 - k * 1.5), Vector3(180, 0, 0), conc)
	_box(root, Vector3(0.3, 30.0, 0.3), s0 + Vector3(3.2, 15.0, -20.0), Vector3.ZERO, steel)
	# 4. Steel portal frames repeating into the fog: no start, no end in sight.
	var f0 := centre + Vector3(-radius * 0.9, 0.0, radius * 0.4)
	for k in 40:
		var p := f0 + Vector3(-k * 9.0, 0, -k * 2.5)
		_box(root, Vector3(0.7, 22.0, 0.7), p + Vector3(0, 11.0, -7.0), Vector3.ZERO, steel)
		_box(root, Vector3(0.7, 22.0, 0.7), p + Vector3(0, 11.0, 7.0), Vector3.ZERO, steel)
		_box(root, Vector3(0.9, 0.9, 15.0), p + Vector3(0, 22.0, 0), Vector3.ZERO, oxide if k % 7 == 0 else steel)
	# 5. A huge slab standing on its corner, pierced by a frame that should not fit.
	var c0 := centre + Vector3(radius * 0.15, 0.0, -radius * 1.1)
	_box(root, Vector3(60.0, 60.0, 8.0), c0 + Vector3(0, 30.0, 0), Vector3(0, 10, 45), conc)
	_box(root, Vector3(1.2, 1.2, 40.0), c0 + Vector3(0, 30.0, 0), Vector3(0, 10, 0), oxide)
	return root


## A glazed opening `width` × `height` centred at `pos`, facing along the yaw's +Z: a dark
## reflective interior, clear panes over it, a graphite frame with mullions every ~1.6 m
## and a transom. No collision (it sits on or in a wall). Glass is a material, not a glow.
static func glazing(parent: Node3D, width: float, height: float, pos: Vector3, yaw_deg: float) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0, yaw_deg, 0)
	parent.add_child(root)
	var frame := material("paint", GRAPHITE)
	_box(root, Vector3(width, height, 0.08), Vector3(0, 0, -0.02), Vector3.ZERO, material("lens", Color("#2A3236")))
	_box(root, Vector3(width - 0.1, height - 0.1, 0.02), Vector3(0, 0, 0.06), Vector3.ZERO, material("glass", Color("#9FB8BE")))
	var bars := maxi(int(width / 1.6), 1)
	for i in bars + 1:
		var x := -width / 2.0 + i * width / bars
		_box(root, Vector3(0.1, height, 0.16), Vector3(x, 0, 0.04), Vector3.ZERO, frame)
	for y in [-height / 2.0, height / 2.0, height * 0.18]:
		_box(root, Vector3(width + 0.1, 0.1, 0.16), Vector3(0, y, 0.04), Vector3.ZERO, frame)
	return root


static func _box(parent: Node3D, size: Vector3, pos: Vector3, rot_deg: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
