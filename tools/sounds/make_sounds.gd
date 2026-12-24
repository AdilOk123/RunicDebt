extends SceneTree
## Создаёт все звуки игры из тонов и шума и кладёт их в game/sounds.
## Запуск: tools\sounds.cmd. Одинаковый запуск даёт одинаковые файлы.
## Чтобы поменять звук, поправь его функцию и запусти снова.

const RATE: int = 44100
const OUT: String = "res://game/sounds/"
## Конец бесшовного звука плавно переходит в начало за это время.
const SEAM: float = 0.5
## Такт мелодии заставки: 72 удара в минуту.
const BAR: float = 60.0 / 72.0 * 4.0
const PEAK_LIMIT: float = 0.89

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _failed: bool = false


func _init() -> void:
	_random.seed = 7
	# Последнее число: громкость, средняя сила самого громкого места.
	_save("step", _step(), 0.1)
	_save("jump", _jump(), 0.12)
	_save("land", _land(), 0.22)
	_save("splash", _splash(0.5), 0.2)
	_save("heat_cast", _heat_cast(), 0.24)
	_save("heat_hit", _heat_hit(), 0.34)
	_save("motion_cast", _motion_cast(), 0.23)
	_save("motion_hit", _motion_hit(), 0.34)
	_save("bounce", _bounce(), 0.15)
	_save("freeze", _freeze(0.8, 16), 0.12)
	_save("still", _still(), 0.17)
	_save("stun", _stun(), 0.2)
	_save("death", _death(), 0.26)
	_save("hurt", _hurt(), 0.26)
	_save("enemy_hurt", _enemy_hurt(), 0.2)
	_save("enemy_fall", _enemy_fall(), 0.24)
	_save("growl", _growl(), 0.17)
	_save("lunge", _lunge(), 0.18)
	_save("charge", _charge(), 0.12)
	_save("enemy_shot", _enemy_shot(), 0.17)
	_save("appear", _appear(), 0.12)
	_save("win", _win(), 0.16)
	_save("pick", _pluck(523.0, 0.16), 0.07)
	_save("switch", _pluck(392.0, 0.12), 0.055)
	_save("open", _two_plucks(294.0, 440.0), 0.08)
	_save("close", _two_plucks(440.0, 294.0), 0.08)
	_save("aim_loop", _aim_loop(3.0), 0.035, true)
	_save("fire_loop", _fire_loop(5.0), 0.085, true)
	_save("water_loop", _water_loop(6.0), 0.012, true)
	_save("steam_loop", _steam_loop(3.0), 0.035, true)
	_save("cave_loop", _cave_loop(12.0), 0.012, true)
	_save("sun_dies", _sun_dies(), 0.3)
	_save("title", _title(), 0.17)
	_save("story_guitar", _story_guitar(), 0.15, true, true)
	_save("story_beat", _story_beat(), 0.16, true, true)
	_save("story_wind", _wind(8.0 + SEAM, 620.0, 160.0, 0.125), 0.022, true)
	_save("wave_clear", _wave_clear(), 0.13)
	quit(1 if _failed else 0)


# --- Герой ---

func _step() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(0.09, 1100.0, 350.0, 120.0, 0.002, 0.02)
	return _mix(sound, _tone(0.08, 130.0, 75.0, 0.02), 0.5)


func _jump() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(0.22, 500.0, 2200.0, 300.0, 0.04, 0.06)
	return _mix(sound, _tone(0.16, 190.0, 320.0, 0.05), 0.35)


func _land() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.22, 135.0, 52.0, 0.06)
	return _mix(sound, _hiss(0.16, 1400.0, 300.0, 80.0, 0.001, 0.035), 0.7)


func _splash(length: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(length, 2600.0, 700.0, 350.0, 0.01, 0.12)
	for n: int in 12:
		var pitch: float = _random.randf_range(350.0, 900.0)
		_mix_at(sound, _tone(0.07, pitch, pitch * 1.6, 0.02), 0.3,
			_random.randf_range(0.03, length - 0.1))
	return sound


func _stun() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.7, 330.0, 95.0, 0.25, 7.0, 0.06)
	return _mix(sound, _tone(0.7, 247.0, 70.0, 0.25, 6.0, 0.06), 0.7)


func _death() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(2.0, 220.0, 146.0, 0.7, 4.0, 0.01)
	sound = _mix(sound, _tone(2.0, 262.0, 174.0, 0.6, 3.6, 0.01), 0.7)
	sound = _mix(sound, _tone(2.0, 110.0, 55.0, 0.8), 1.0)
	return _mix(sound, _freeze(1.6, 26), 0.6)


func _hurt() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.4, 260.0, 70.0, 0.1, 18.0, 0.12)
	return _mix(sound, _hiss(0.25, 2200.0, 300.0, 120.0, 0.001, 0.05), 0.8)


# --- Враги ---

func _enemy_hurt() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.24, 420.0, 170.0, 0.07, 24.0, 0.1)
	sound = _mix(sound, _hiss(0.16, 2600.0, 500.0, 200.0, 0.001, 0.035), 0.7)
	# Низкий толчок: удар слышно телом.
	return _mix(sound, _tone(0.24, 150.0, 48.0, 0.06), 1.1)


func _enemy_fall() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.6, 330.0, 45.0, 0.17, 13.0, 0.12)
	sound = _mix(sound, _hiss(0.5, 1800.0, 200.0, 90.0, 0.002, 0.12), 0.9)
	sound = _mix(sound, _tone(0.5, 110.0, 34.0, 0.15), 1.2)
	# Осколки звенят, разлетаясь.
	for n: int in 6:
		var pitch: float = [1175.0, 1480.0, 988.0, 1760.0, 1319.0, 880.0][n]
		_mix_at(sound, _tone(0.14, pitch, pitch * 0.94, 0.035), 0.16, 0.05 + n * 0.055)
	return sound


## Рык нарастает столько же, сколько длится замах.
func _growl() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.6, 85.0, 130.0, 1.0, 31.0, 0.22)
	sound = _mix(sound, _hiss(0.6, 500.0, 900.0, 120.0, 0.52, 0.05), 0.7)
	for n: int in sound.size():
		sound[n] *= 0.35 + 0.65 * n / sound.size()
	return sound


func _lunge() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(0.3, 700.0, 2100.0, 250.0, 0.03, 0.08)
	return _mix(sound, _tone(0.25, 180.0, 90.0, 0.08, 25.0, 0.15), 0.8)


func _charge() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(1.1, 220.0, 640.0, 3.0, 9.0, 0.02)
	sound = _mix(sound, _tone(1.1, 331.0, 966.0, 3.0), 0.4)
	for n: int in sound.size():
		sound[n] *= pow(float(n) / sound.size(), 1.5)
	return sound


func _enemy_shot() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.3, 620.0, 150.0, 0.08)
	return _mix(sound, _hiss(0.3, 2400.0, 500.0, 200.0, 0.004, 0.06), 0.8)


func _appear() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(1.1, 70.0, 210.0, 4.0, 6.0, 0.06)
	sound = _mix(sound, _tone(1.1, 105.0, 318.0, 4.0, 5.0, 0.06), 0.6)
	for n: int in sound.size():
		var share: float = float(n) / sound.size()
		sound[n] *= share * minf(1.0, (1.0 - share) * 8.0)
	return sound


## Короткий подъём из трёх нот: волна отбита.
func _wave_clear() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(1.4)
	for n: int in 3:
		_mix_at(sound, _pluck([440.0, 587.0, 880.0][n], 0.26), 1.0, n * 0.09)
	return sound


func _win() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(2.4)
	for n: int in 5:
		_mix_at(sound, _pluck([294.0, 370.0, 440.0, 587.0, 740.0][n], 0.32), 1.0, n * 0.14)
	return sound


# --- Магия ---

func _heat_cast() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(0.45, 500.0, 2600.0, 160.0, 0.05, 0.13)
	return _mix(sound, _tone(0.35, 95.0, 180.0, 0.12), 0.8)


func _heat_hit() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.7, 120.0, 38.0, 0.18)
	sound = _mix(sound, _hiss(0.7, 2400.0, 250.0, 60.0, 0.003, 0.14), 1.0)
	for n: int in 10:
		_mix_at(sound, _hiss(0.02, 4000.0, 1500.0, 600.0, 0.0005, 0.004), 0.5,
			_random.randf_range(0.1, 0.6))
	return sound


func _motion_cast() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(0.4, 900.0, 3000.0, 700.0, 0.03, 0.09)
	sound = _mix(sound, _tone(0.4, 240.0, 520.0, 0.11, 14.0, 0.03), 0.6)
	return _mix(sound, _tone(0.3, 100.0, 210.0, 0.1), 0.7)


func _motion_hit() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.6, 210.0, 46.0, 0.14, 11.0, 0.1)
	sound = _mix(sound, _tone(0.5, 420.0, 130.0, 0.08), 0.35)
	return _mix(sound, _hiss(0.4, 1500.0, 350.0, 120.0, 0.002, 0.07), 0.6)


func _bounce() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.28, 560.0, 540.0, 0.06)
	return _mix(sound, _tone(0.2, 1126.0, 1100.0, 0.03), 0.4)


## Тихие стеклянные звоны, рассыпанные по времени: лёд схватывается.
func _freeze(length: float, count: int) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(length, 3500.0, 1800.0, 1200.0, 0.02, length * 0.2)
	for n: int in count:
		var pitch: float = [1568.0, 1760.0, 2093.0, 2349.0, 2637.0, 3136.0][n % 6]
		var start: float = length * 0.7 * pow(_random.randf(), 1.6)
		_mix_at(sound, _tone(minf(0.3, length - start), pitch, pitch, 0.06), 0.4, start)
	return sound


## Вода теряет движение: звук вязнет и опускается.
func _still() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(0.55, 380.0, 82.0, 0.17, 9.0, 0.05)
	return _mix(sound, _hiss(0.5, 1600.0, 180.0, 90.0, 0.01, 0.12), 0.8)


# --- Экран сборки ---

func _pluck(pitch: float, decay: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(decay * 4.0, pitch, pitch, decay * 0.6)
	sound = _mix(sound, _tone(decay * 2.0, pitch * 2.0, pitch * 2.0, decay * 0.25), 0.35)
	return _mix(sound, _tone(decay, pitch * 3.0, pitch * 3.0, decay * 0.1), 0.15)


func _two_plucks(first: float, second: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(0.7)
	_mix_at(sound, _pluck(first, 0.13), 1.0, 0.0)
	_mix_at(sound, _pluck(second, 0.13), 0.9, 0.08)
	return sound


# --- Бесшовные ---

func _aim_loop(length: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(length + SEAM)
	for part: Array in [[98.0, 1.0], [147.0, 0.6], [196.0, 0.35], [294.0, 0.12]]:
		var pitch: float = part[0]
		for n: int in sound.size():
			var t: float = float(n) / RATE
			sound[n] += sin(TAU * pitch * t) * part[1] * (0.75 + 0.25 * sin(TAU * t * pitch / 147.0))
	return sound


func _fire_loop(length: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _wind(length + SEAM, 420.0, 60.0, 3.0)
	for n: int in int(length * 15.0):
		var loud: float = 0.15 + 0.9 * pow(_random.randf(), 3.0)
		_mix_at(sound, _hiss(0.03, 3800.0, 1200.0, 500.0, 0.0005, _random.randf_range(0.002, 0.007)),
			loud, _random.randf_range(0.0, length + SEAM - 0.05))
	return sound


func _water_loop(length: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _wind(length + SEAM, 700.0, 220.0, 1.2)
	for n: int in int(length * 5.0):
		var pitch: float = _random.randf_range(300.0, 750.0)
		_mix_at(sound, _tone(0.1, pitch, pitch * 1.35, 0.025), _random.randf_range(0.1, 0.45),
			_random.randf_range(0.0, length + SEAM - 0.12))
	return sound


func _steam_loop(length: float) -> PackedFloat32Array:
	return _wind(length + SEAM, 5200.0, 1800.0, 2.0)


func _cave_loop(length: float) -> PackedFloat32Array:
	return _wind(length + SEAM, 240.0, 60.0, 0.25)


# --- Заставка ---

## Солнце гаснет: всё сползает вниз, потом схватывается лёд.
func _sun_dies() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(5.0, 196.0, 27.0, 1.8, 3.0, 0.01)
	sound = _mix(sound, _tone(5.0, 293.0, 41.0, 1.4, 2.3, 0.01), 0.55)
	sound = _mix(sound, _hiss(4.0, 900.0, 90.0, 40.0, 0.25, 1.1), 0.6)
	_mix_at(sound, _freeze(2.6, 40), 0.3, 2.2)
	return sound


## Низкий колокол и светлый отзвук над ним.
func _title() -> PackedFloat32Array:
	var sound: PackedFloat32Array = _tone(5.0, 73.4, 73.4, 1.6)
	for part: Array in [[146.8, 0.7], [220.0, 0.45], [293.7, 0.35], [441.5, 0.2], [809.0, 0.08]]:
		sound = _mix(sound, _tone(4.0, part[0], part[0], 1.5 - part[0] * 0.0012), part[1])
	for n: int in 4:
		_mix_at(sound, _pluck([587.3, 698.5, 880.0, 1174.7][n], 0.45), 0.16, 0.25 + n * 0.16)
	return sound


## Своя мелодия заставки: медленный грустный перебор на гитаре, восемь тактов в ре миноре.
## Каждая строка это такт: бас и ноты по восьмым. Ноль: пауза.
func _story_guitar() -> PackedFloat32Array:
	var bars: Array[Array] = [
		[146.8, 0.0, 220.0, 329.6, 349.2, 0.0, 220.0, 0.0],
		[116.5, 0.0, 220.0, 293.7, 349.2, 329.6, 0.0, 293.7],
		[98.0, 0.0, 196.0, 293.7, 349.2, 0.0, 233.1, 0.0],
		[110.0, 0.0, 220.0, 293.7, 329.6, 277.2, 0.0, 220.0],
		[146.8, 0.0, 220.0, 349.2, 440.0, 0.0, 349.2, 329.6],
		[116.5, 0.0, 233.1, 293.7, 440.0, 392.0, 0.0, 349.2],
		[98.0, 0.0, 233.1, 293.7, 392.0, 0.0, 349.2, 293.7],
		[110.0, 0.0, 220.0, 329.6, 277.2, 0.0, 0.0, 0.0],
	]
	var sound: PackedFloat32Array = _silence(BAR * bars.size())
	var strings: Dictionary[float, PackedFloat32Array] = {}
	for bar: int in bars.size():
		for n: int in 8:
			var pitch: float = bars[bar][n]
			if pitch == 0.0:
				continue
			if not strings.has(pitch):
				strings[pitch] = _string(3.2, pitch)
			# Живая рука играет не совсем ровно.
			var start: float = (bar + n / 8.0) * BAR + _random.randf_range(0.0, 0.014)
			var loud: float = (0.95 if n == 0 else 0.7) * _random.randf_range(0.85, 1.0)
			_mix_around(sound, strings[pitch], loud, start)
			# Отзвук комнаты.
			for echo: Array in [[0.083, 0.2], [0.139, 0.15], [0.227, 0.11], [0.417, 0.13], [0.834, 0.06]]:
				_mix_around(sound, strings[pitch], loud * echo[1], start + echo[0])
	# Шорох старой плёнки и редкие щелчки.
	_mix_around(sound, _hiss(BAR * bars.size(), 5200.0, 5200.0, 1500.0, 0.0001, 1.0e9), 0.018, 0.0)
	for n: int in 34:
		_mix_around(sound, _hiss(0.01, 5000.0, 2500.0, 900.0, 0.0003, 0.0015),
			_random.randf_range(0.03, 0.12), _random.randf() * BAR * bars.size())
	return sound


## Глухой бит под перебор: бочка, щелчок на третью долю, тихие тарелки и низкий бас.
func _story_beat() -> PackedFloat32Array:
	var roots: Array[float] = [73.4, 58.3, 49.0, 55.0, 73.4, 58.3, 49.0, 55.0]
	var sound: PackedFloat32Array = _silence(BAR * roots.size())
	var kick: PackedFloat32Array = _tone(0.35, 125.0, 44.0, 0.1)
	var snap: PackedFloat32Array = _mix(_hiss(0.3, 2600.0, 900.0, 500.0, 0.001, 0.06),
		_tone(0.12, 210.0, 160.0, 0.03), 0.5)
	var hat: PackedFloat32Array = _hiss(0.06, 9000.0, 7000.0, 4500.0, 0.0005, 0.012)
	for bar: int in roots.size():
		var start: float = bar * BAR
		var kicks: Array = [0.0, 0.4375, 0.625] if bar % 2 == 0 else [0.0, 0.375, 0.6875]
		for at: float in kicks:
			_mix_around(sound, kick, 0.8 if at == 0.0 else 0.6, start + at * BAR)
		_mix_around(sound, snap, 0.42, start + 0.5 * BAR)
		for n: int in 8:
			_mix_around(sound, hat, 0.09 if n % 2 == 0 else 0.055, start + n / 8.0 * BAR)
		if bar % 4 == 3:
			for n: int in 3:
				_mix_around(sound, hat, 0.06, start + (0.75 + n / 24.0) * BAR)
		_mix_around(sound, _tone(BAR * 0.6, roots[bar], roots[bar], 0.9), 0.5, start)
	return sound


## Щипок струны: короткий шум бегает по кругу и постепенно смягчается.
func _string(length: float, pitch: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(length)
	var size: int = int(RATE / pitch)
	# Остаток периода добираем точкой между соседними, иначе струна фальшивит.
	var part: float = RATE / pitch - 0.5 - size
	if part < 0.0:
		size -= 1
		part += 1.0
	var ring: PackedFloat32Array = []
	ring.resize(size + 1)
	var soft: float = 0.0
	for n: int in ring.size():
		soft += (_random.randf_range(-1.0, 1.0) - soft) * 0.32
		ring[n] = soft
	var keep: float = pow(0.001, 1.0 / (pitch * 3.4))
	var place: int = 0
	var before: float = 0.0
	for n: int in sound.size():
		var count: int = ring.size()
		var old: float = ring[(place + 1) % count] * (1.0 - part) + ring[place] * part
		sound[n] = old * minf(1.0, float(n) / 60.0) * minf(1.0, float(sound.size() - n) / 4000.0)
		ring[place] = (old + before) * 0.5 * keep
		before = old
		place = (place + 1) % count
	var scale: float = 1.0 / maxf(0.0001, _peak(sound))
	for n: int in sound.size():
		sound[n] *= scale
	return sound


## Добавляет звук по кругу: что не влезло в конец, продолжается в начале. Стыка не слышно.
func _mix_around(sound: PackedFloat32Array, part: PackedFloat32Array, loud: float, start: float) -> void:
	var first: int = int(start * RATE)
	var size: int = sound.size()
	for n: int in part.size():
		sound[(first + n) % size] += part[n] * loud


# --- Кирпичики ---

func _silence(length: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = []
	sound.resize(int(length * RATE))
	return sound


## Тон, который скользит от одной высоты к другой и затухает.
func _tone(
	length: float, from: float, to: float, decay: float, wobble: float = 0.0, depth: float = 0.0
) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(length)
	var phase: float = 0.0
	for n: int in sound.size():
		var t: float = float(n) / RATE
		var pitch: float = from * pow(to / from, t / length) * (1.0 + depth * sin(TAU * wobble * t))
		phase += TAU * pitch / RATE
		sound[n] = sin(phase) * exp(-t / decay) * minf(1.0, t / 0.004)
	return sound


## Шум между двумя частотами. Верхняя граница скользит, звук нарастает и затухает.
func _hiss(
	length: float, from: float, to: float, low: float, attack: float, decay: float
) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _silence(length)
	var a: float = 0.0
	var b: float = 0.0
	var under: float = 0.0
	var low_share: float = 1.0 - exp(-TAU * low / RATE)
	for n: int in sound.size():
		var t: float = float(n) / RATE
		var share: float = 1.0 - exp(-TAU * from * pow(to / from, t / length) / RATE)
		a += (_random.randf_range(-1.0, 1.0) - a) * share
		b += (a - b) * share
		under += (b - under) * low_share
		var loud: float = t / attack if t < attack else exp(-(t - attack) / decay)
		sound[n] = (b - under) * loud
	return sound


## Ровный шум, который дышит со скоростью breath.
func _wind(length: float, high: float, low: float, breath: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = _hiss(length, high, high, low, 0.0001, 1.0e9)
	var turns: float = _random.randf() * TAU
	for n: int in sound.size():
		var t: float = float(n) / RATE
		sound[n] *= 0.7 + 0.2 * sin(TAU * breath * t + turns) + 0.1 * sin(TAU * breath * 2.7 * t)
	return sound


func _mix(first: PackedFloat32Array, second: PackedFloat32Array, loud: float) -> PackedFloat32Array:
	var sound: PackedFloat32Array = first.duplicate()
	if second.size() > sound.size():
		sound.resize(second.size())
	var scale: float = loud * _peak(first) / maxf(0.0001, _peak(second))
	for n: int in second.size():
		sound[n] += second[n] * scale
	return sound


## Добавляет звук в готовый, начиная с секунды start.
func _mix_at(sound: PackedFloat32Array, part: PackedFloat32Array, loud: float, start: float) -> void:
	var first: int = int(start * RATE)
	var scale: float = loud * maxf(0.05, _peak(sound)) / maxf(0.0001, _peak(part)) \
		if first > 0 else loud
	for n: int in mini(part.size(), sound.size() - first):
		sound[first + n] += part[n] * minf(scale, 40.0)


func _peak(sound: PackedFloat32Array) -> float:
	var peak: float = 0.0
	for value: float in sound:
		peak = maxf(peak, absf(value))
	return peak


## Сила самого громкого отрезка в 50 мс: ближе к тому, как громкость слышит ухо.
func _loudness(sound: PackedFloat32Array) -> float:
	var part: int = RATE / 20
	var loudest: float = 0.0
	for start: int in range(0, sound.size(), part):
		var sum: float = 0.0
		for n: int in range(start, mini(start + part, sound.size())):
			sum += sound[n] * sound[n]
		loudest = maxf(loudest, sqrt(sum / part))
	return loudest


## round_already: звук сложен по кругу, сглаживать стык не нужно.
func _save(
	title: String, sound: PackedFloat32Array, level: float, loop: bool = false,
	round_already: bool = false
) -> void:
	if loop and not round_already:
		var seam: int = int(SEAM * RATE)
		var kept: int = sound.size() - seam
		for n: int in seam:
			var share: float = float(n) / seam
			sound[n] = sound[n] * sqrt(share) + sound[kept + n] * sqrt(1.0 - share)
		sound.resize(kept)
	elif not loop:
		# Обрыв в конце щёлкнул бы.
		var tail: int = mini(RATE / 50, sound.size())
		for n: int in tail:
			sound[sound.size() - 1 - n] *= float(n) / tail
	var scale: float = level / _loudness(sound)
	var peak: float = _peak(sound) * scale
	if peak > PEAK_LIMIT:
		scale *= PEAK_LIMIT / peak
	var data: StreamPeerBuffer = StreamPeerBuffer.new()
	for value: float in sound:
		data.put_16(roundi(value * scale * 32767.0))
	_write_wav(title, data.data_array, sound.size() if loop else 0)
	var seam_jump: float = absf(sound[0] - sound[sound.size() - 1]) * scale if loop else 0.0
	print("%-12s %5.2f с  пик %.2f  громкость %.3f%s" % [title, float(sound.size()) / RATE,
		minf(peak, PEAK_LIMIT), _loudness(sound) * scale,
		"  стык %.3f" % seam_jump if loop else ""])
	if is_nan(peak) or peak < 0.01 or seam_jump > 0.05:
		push_error("Плохой звук: " + title)
		_failed = true


## Обычный WAV: один канал, 16 бит. Отметка о повторе лежит в самом файле.
func _write_wav(title: String, samples: PackedByteArray, loop_length: int) -> void:
	var file: FileAccess = FileAccess.open(OUT + title + ".wav", FileAccess.WRITE)
	var loop_size: int = 68 if loop_length > 0 else 0
	file.store_buffer("RIFF".to_ascii_buffer())
	file.store_32(36 + samples.size() + loop_size)
	file.store_buffer("WAVEfmt ".to_ascii_buffer())
	file.store_32(16)
	file.store_16(1)
	file.store_16(1)
	file.store_32(RATE)
	file.store_32(RATE * 2)
	file.store_16(2)
	file.store_16(16)
	file.store_buffer("data".to_ascii_buffer())
	file.store_32(samples.size())
	file.store_buffer(samples)
	if loop_length > 0:
		file.store_buffer("smpl".to_ascii_buffer())
		file.store_32(60)
		for value: int in [0, 0, 1000000000 / RATE, 60, 0, 0, 0, 1, 0,
				0, 0, 0, loop_length - 1, 0, 0]:
			file.store_32(value)
