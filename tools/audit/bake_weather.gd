extends SceneTree
## Offline density field for the winter sky. Scalar channels stay linear.
## Run with --headless --audio-driver Dummy --script res://tools/audit/bake_weather.gd.
const SIDE := 1024
const TARGET := "res://assets/ours/weather/winter_deck.res"


func _initialize() -> void:
	var banks := _field(413, 0.0044, 7, 0.54)
	var erosion := _field(952, 0.015, 5, 0.56)
	var grain := _field(119, 0.052, 4, 0.51)
	var packed := PackedByteArray()
	packed.resize(SIDE * SIDE * 3)
	for i in SIDE * SIDE:
		packed[i * 3] = banks[i]
		packed[i * 3 + 1] = erosion[i]
		packed[i * 3 + 2] = grain[i]
	var img := Image.create_from_data(SIDE, SIDE, false, Image.FORMAT_RGB8, packed)
	# Supply the graphics driver with four-byte texels even at the last two mips.
	img.convert(Image.FORMAT_RGBA8)
	img.generate_mipmaps()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(TARGET.get_base_dir()))
	var err := ResourceSaver.save(ImageTexture.create_from_image(img), TARGET, ResourceSaver.FLAG_COMPRESS)
	print("Weather field ", TARGET, " ", error_string(err))
	quit(0 if err == OK else 1)


func _field(seed_value: int, frequency: float, octaves: int, gain: float) -> PackedByteArray:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.07
	noise.fractal_gain = gain
	var layer := noise.get_seamless_image(SIDE, SIDE, false, false, 0.25)
	layer.convert(Image.FORMAT_L8)
	return layer.get_data()
