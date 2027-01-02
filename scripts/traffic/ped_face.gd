class_name PedFace
extends Node
## Twarz postaci: mruganie i mimika. Modele nie mają powiek ani kości twarzy (oczy są namalowane), więc robi to
## shaders/pedestrian.gdshader: powiekę domalowuje w otworze oka, a brwi i kąciki ust lekko przesuwa.
##
## Żeby shader wiedział, gdzie na twarzy jest dany punkt, fit() dopisuje do siatki jej własne położenie spoczynkowe
## (CUSTOM0-2) - raz na model, przy pierwszym użyciu, więc pliki .glb zostają bez zmian.
##
## Jako węzeł (dziecko pieszego) prowadzi minę na bieżąco: z charakteru (PedSocial), nastroju klienta, tonu kwestii
## z dymka, gestu, wypitego i tego, czy leży. Wszystko to jest już u każdego gracza, więc nic nie idzie po sieci.
## Goście domów i kasyna nie są przechodniami - ich twarz prowadzi GuestFace.
##
## Położenia w DATA są w układzie kości głowy (metry; x - lewa strona postaci, y - w górę). Otwory oczu: 11 punktów
## górnej i dolnej powieki od x[0] do x[1] (oko prawe) i od x[2] do x[3] (lewe), w dziesiątych częściach milimetra.

const POINTS: int = 11
const DATA: Dictionary = {
	"ziomek": {"mouth": Vector3(0.06, 0.073, 0.073), "gain": Vector2(1.2, 1), "brow": Vector3(0, 0, 0.025)},
	"kark": {"mouth": Vector3(0.046, 0.11, 0.11), "gain": Vector2(0.7, 1), "brow": Vector3(0.245, 0.265, 0.025),
		"x": [-1275, -491, 426, 1240], "lids": ["d4805d", "d17f5c"], "skin": [1, 1],
		"top": [2275, 2372, 2432, 2440, 2412, 2367, 2333, 2296, 2259, 2225, 2199, 2188, 2214, 2249, 2285, 2323, 2357, 2398, 2425, 2420, 2360, 2262],
		"low": [2219, 2141, 2054, 2017, 2002, 1991, 2002, 2017, 2048, 2097, 2164, 2151, 2084, 2036, 2005, 1990, 1980, 1991, 2006, 2044, 2132, 2211]},
	"babcia": {"mouth": Vector3(0.08, -0.025, -0.027), "gain": Vector2(1.5, 1), "brow": Vector3(0.155, 0.16, 0.012),
		"x": [-1229, -553, 451, 1132], "lids": ["eab59c", "ebb59d"], "skin": [1, 1],
		"top": [1060, 1074, 1078, 1074, 1064, 1054, 1044, 1034, 1021, 1000, 980, 951, 967, 985, 1001, 1004, 1004, 1004, 1004, 1003, 995, 984],
		"low": [986, 905, 844, 801, 771, 757, 755, 765, 787, 832, 893, 871, 791, 738, 719, 715, 718, 727, 744, 772, 824, 897]},
	"grubas": {"mouth": Vector3(0.08, 0.145, 0.15), "gain": Vector2(1, 1), "brow": Vector3(0.335, 0.33, 0.025),
		"x": [-1352, -496, 528, 1364], "lids": ["cf9072", "cf8d71"], "skin": [1, 1],
		"top": [2789, 2830, 2864, 2888, 2896, 2903, 2910, 2912, 2910, 2904, 2848, 2869, 2889, 2903, 2913, 2916, 2914, 2906, 2884, 2854, 2822, 2782],
		"low": [2616, 2560, 2529, 2520, 2521, 2523, 2536, 2551, 2576, 2615, 2686, 2688, 2618, 2569, 2536, 2516, 2509, 2510, 2517, 2531, 2563, 2611]},
	"nerd": {"mouth": Vector3(0.087, 0.149, 0.127), "gain": Vector2(1, 1.5), "brow": Vector3(0.345, 0.345, 0.008),
		"x": [-1244, -511, 491, 1217], "lids": ["d9ac99", "deb19d"], "skin": [1, 1],
		"top": [2817, 2949, 3022, 3067, 3095, 3110, 3115, 3109, 3081, 3017, 2894, 2925, 3011, 3070, 3092, 3102, 3102, 3102, 3079, 3016, 2932, 2775],
		"low": [2597, 2508, 2453, 2431, 2423, 2426, 2438, 2465, 2518, 2610, 2734, 2827, 2688, 2560, 2486, 2449, 2423, 2415, 2424, 2451, 2509, 2600]},
	"czarnababa": {"mouth": Vector3(0.061, 0.111, 0.111), "gain": Vector2(1.4, 1), "brow": Vector3(0.29, 0.29, 0.025),
		"x": [-1162, -393, 421, 1187], "lids": ["7a4c37", "7b4d36"], "skin": [1, 1],
		"top": [2435, 2458, 2471, 2483, 2491, 2486, 2477, 2465, 2448, 2413, 2377, 2390, 2430, 2453, 2465, 2474, 2481, 2487, 2484, 2471, 2458, 2438],
		"low": [2215, 2141, 2095, 2074, 2071, 2070, 2076, 2085, 2108, 2153, 2217, 2229, 2162, 2120, 2092, 2075, 2069, 2072, 2080, 2099, 2145, 2211]},
	"czarnygruby": {"mouth": Vector3(0.09, 0.068, 0.085), "gain": Vector2(1.5, 1), "brow": Vector3(0.272, 0.28, 0.006)},
	"meksykanin": {"mouth": Vector3(0.07, 0.15, 0.15), "gain": Vector2(1, 1), "brow": Vector3(0.335, 0.335, 0.025),
		"x": [-1282, -508, 498, 1269], "lids": ["b87453", "b57653"], "skin": [1, 1],
		"top": [2784, 2851, 2889, 2910, 2925, 2937, 2949, 2953, 2943, 2924, 2899, 2874, 2925, 2941, 2950, 2949, 2940, 2924, 2906, 2886, 2841, 2772],
		"low": [2636, 2586, 2552, 2542, 2546, 2555, 2569, 2588, 2616, 2656, 2725, 2735, 2678, 2632, 2597, 2570, 2552, 2543, 2540, 2554, 2586, 2638]},
	"chinczyk": {"mouth": Vector3(0.087, 0.139, 0.119), "gain": Vector2(1, 1.5), "brow": Vector3(0.32, 0.32, 0.008),
		"x": [-1074, -483, 483, 1072], "lids": ["d5a180", "d6a282"], "skin": [1, 1],
		"top": [2555, 2599, 2629, 2651, 2663, 2668, 2669, 2663, 2634, 2593, 2549, 2488, 2593, 2631, 2654, 2666, 2673, 2660, 2640, 2620, 2589, 2550],
		"low": [2381, 2378, 2368, 2355, 2345, 2339, 2339, 2346, 2358, 2372, 2384, 2381, 2369, 2355, 2344, 2338, 2340, 2349, 2362, 2375, 2381, 2379]},
	"wazniak": {"mouth": Vector3(0.115, 0.18, 0.172), "gain": Vector2(0.8, 1.4), "brow": Vector3(0.385, 0.37, 0.025),
		"x": [-1495, -533, 508, 1467], "lids": ["e6ab8e", "e7ab8e"], "skin": [1, 1],
		"top": [2997, 3065, 3102, 3137, 3172, 3185, 3189, 3186, 3174, 3144, 3112, 3115, 3150, 3180, 3184, 3184, 3183, 3177, 3146, 3108, 3066, 3009],
		"low": [2916, 2880, 2845, 2821, 2814, 2816, 2822, 2838, 2867, 2913, 2976, 2975, 2913, 2873, 2845, 2829, 2821, 2816, 2825, 2848, 2887, 2934]},
	"influ": {"mouth": Vector3(0.062, 0.097, 0.097), "gain": Vector2(1, 1), "brow": Vector3(0.313, 0.313, 0.025),
		"x": [-1415, -405, 390, 1397], "lids": ["598ca4", "5a8da5"], "skin": [0, 0],
		"top": [2419, 2432, 2446, 2452, 2455, 2455, 2444, 2429, 2414, 2399, 2392, 2397, 2402, 2415, 2428, 2441, 2454, 2461, 2457, 2452, 2437, 2420],
		"low": [2088, 1980, 1913, 1873, 1859, 1856, 1862, 1878, 1912, 1975, 2072, 2081, 1983, 1919, 1884, 1864, 1855, 1855, 1867, 1904, 1972, 2083]},
	"mafiozo": {"mouth": Vector3(0.113, 0.183, 0.161), "gain": Vector2(1, 1.5), "brow": Vector3(0.385, 0.37, 0.025),
		"x": [-1400, -483, 460, 1357], "lids": ["e2a284", "e4a386"], "skin": [1, 1],
		"top": [3033, 3101, 3140, 3161, 3177, 3181, 3182, 3183, 3184, 3172, 3138, 3157, 3172, 3181, 3187, 3194, 3196, 3175, 3152, 3128, 3087, 3028],
		"low": [2930, 2872, 2833, 2811, 2802, 2802, 2808, 2822, 2850, 2901, 2979, 3003, 2931, 2877, 2847, 2824, 2806, 2803, 2806, 2823, 2861, 2918]},
	"dziadek": {"mouth": Vector3(0.097, 0.08, 0.1), "gain": Vector2(1.3, 1), "brow": Vector3(0.34, 0.345, 0.025),
		"x": [-1605, -395, 398, 1602], "lids": ["fcb9a5", "fcb9a5"], "skin": [1, 1],
		"top": [2588, 2673, 2724, 2755, 2779, 2789, 2796, 2788, 2776, 2752, 2715, 2710, 2752, 2776, 2791, 2799, 2793, 2776, 2757, 2721, 2671, 2593],
		"low": [2528, 2420, 2348, 2305, 2290, 2288, 2296, 2318, 2353, 2436, 2547, 2541, 2428, 2356, 2316, 2295, 2288, 2290, 2304, 2347, 2422, 2534]},
	"diler": {"mouth": Vector3(0.094, 0.033, 0.074), "gain": Vector2(1.3, 0.8), "brow": Vector3(0, 0, 0.025)},
	"zul": {"mouth": Vector3(0.1, 0.102, 0.086), "gain": Vector2(1, 1.4), "brow": Vector3(0.31, 0.315, 0.025),
		"x": [-1450, -480, 465, 1510], "lids": ["e5a393", "aa7c8f"], "skin": [1, 0],
		"top": [2422, 2462, 2494, 2520, 2541, 2557, 2572, 2583, 2593, 2592, 2570, 2565, 2588, 2582, 2577, 2568, 2555, 2537, 2516, 2489, 2462, 2440],
		"low": [2315, 2233, 2174, 2136, 2118, 2117, 2129, 2156, 2204, 2281, 2388, 2374, 2270, 2194, 2148, 2120, 2108, 2114, 2138, 2194, 2280, 2398]},
	"robotnik": {"mouth": Vector3(0.1, 0.172, 0.163), "gain": Vector2(1.2, 1), "brow": Vector3(0.355, 0.365, 0.025),
		"x": [-1359, -613, 516, 1314], "lids": ["d38673", "d08774"], "skin": [1, 1],
		"top": [3016, 3045, 3076, 3108, 3133, 3146, 3156, 3164, 3161, 3152, 3131, 3127, 3146, 3164, 3166, 3166, 3156, 3143, 3120, 3092, 3059, 3020],
		"low": [2886, 2847, 2825, 2817, 2817, 2822, 2837, 2856, 2892, 2945, 3001, 2996, 2928, 2884, 2858, 2840, 2833, 2826, 2827, 2834, 2856, 2901]},
	"brygadzista": {"mouth": Vector3(0.105, 0.112, 0.14), "gain": Vector2(1.3, 0.8), "brow": Vector3(0.337, 0.35, 0.022),
		"x": [-1455, -540, 532, 1455], "lids": ["d3927b", "d7937e"], "skin": [1, 1],
		"top": [2889, 2927, 2954, 2977, 3001, 3014, 3014, 3013, 3012, 3001, 2952, 2935, 2999, 3008, 3010, 3012, 3014, 3012, 2981, 2947, 2913, 2869],
		"low": [2760, 2666, 2615, 2596, 2595, 2601, 2614, 2635, 2667, 2730, 2824, 2822, 2732, 2671, 2632, 2607, 2597, 2594, 2600, 2627, 2680, 2750]},
	"pimp": {"mouth": Vector3(0.088, 0.146, 0.144), "gain": Vector2(1.2, 0.9), "brow": Vector3(0.391, 0.384, 0.022),
		"x": [-1405, -468, 470, 1420], "lids": ["8b5d45", "8c5d46"], "skin": [1, 1],
		"top": [2906, 2978, 3027, 3070, 3094, 3104, 3107, 3100, 3080, 3050, 2978, 2972, 3052, 3083, 3098, 3104, 3106, 3094, 3071, 3022, 2971, 2896],
		"low": [2778, 2723, 2679, 2662, 2656, 2660, 2672, 2695, 2733, 2789, 2854, 2852, 2786, 2731, 2696, 2671, 2657, 2652, 2658, 2676, 2722, 2780]},
	"moherowa": {"mouth": Vector3(0.06, 0.119, 0.131), "gain": Vector2(1.5, 0.9), "brow": Vector3(0.312, 0.325, 0.02),
		"x": [-1352, -463, 445, 1344], "lids": ["ecae95", "eaae94"], "skin": [1, 1],
		"top": [2733, 2787, 2810, 2821, 2827, 2833, 2829, 2822, 2805, 2775, 2730, 2725, 2768, 2800, 2821, 2834, 2837, 2832, 2824, 2811, 2788, 2757],
		"low": [2528, 2474, 2438, 2406, 2386, 2374, 2372, 2386, 2415, 2465, 2537, 2556, 2477, 2419, 2388, 2376, 2376, 2384, 2400, 2424, 2460, 2516]},
	"profesor": {"mouth": Vector3(0.066, 0.14, 0.141), "gain": Vector2(1.4, 1.1), "brow": Vector3(0.375, 0.37, 0.025),
		"x": [-1394, -556, 521, 1387], "lids": ["e0ac98", "dfad99"], "skin": [1, 1],
		"top": [2934, 3054, 3150, 3203, 3250, 3267, 3271, 3254, 3206, 3137, 3001, 2970, 3115, 3196, 3239, 3262, 3263, 3243, 3209, 3156, 3067, 2946],
		"low": [2856, 2810, 2774, 2753, 2738, 2738, 2744, 2761, 2789, 2835, 2894, 2865, 2821, 2783, 2759, 2746, 2742, 2742, 2762, 2785, 2818, 2860]},
	"listonosz": {"mouth": Vector3(0.09, 0.135, 0.10), "gain": Vector2(1.2, 1), "brow": Vector3(0.35, 0.33, 0.025),
		"x": [-1182, -558, 521, 1184], "lids": ["e1a68c", "e3a68d"], "skin": [1, 1],
		"top": [2768, 2835, 2881, 2913, 2932, 2940, 2945, 2944, 2928, 2891, 2841, 2786, 2861, 2908, 2938, 2944, 2944, 2933, 2907, 2876, 2827, 2763],
		"low": [2522, 2493, 2464, 2446, 2431, 2425, 2425, 2435, 2461, 2504, 2564, 2590, 2518, 2467, 2442, 2431, 2429, 2433, 2442, 2469, 2508, 2561]},
	"gliniarz": {"mouth": Vector3(0.085, 0.145, 0.16), "gain": Vector2(1.2, 0.8), "brow": Vector3(0.375, 0.365, 0.025),
		"x": [-1442, -533, 515, 1430], "lids": ["a16958", "9f6a54"], "skin": [1, 1],
		"top": [3063, 3236, 3287, 3315, 3326, 3334, 3333, 3322, 3306, 3234, 3081, 3090, 3250, 3301, 3320, 3329, 3332, 3326, 3311, 3241, 3160, 3051],
		"low": [2964, 2904, 2871, 2853, 2847, 2848, 2857, 2874, 2899, 2939, 2998, 3015, 2949, 2899, 2872, 2858, 2846, 2845, 2852, 2866, 2899, 2950]},
	"kamerdyner": {"mouth": Vector3(0.11, 0.162, 0.206), "gain": Vector2(1.5, 0.6), "brow": Vector3(0.372, 0.33, 0.02),
		"x": [-1447, -520, 518, 1447], "lids": ["736d71", "776f72"], "skin": [0, 0],
		"top": [2886, 3009, 3101, 3165, 3199, 3228, 3250, 3244, 3236, 3215, 3134, 3165, 3217, 3243, 3242, 3240, 3217, 3188, 3157, 3096, 2996, 2836],
		"low": [2725, 2742, 2760, 2778, 2795, 2814, 2832, 2863, 2901, 2955, 3022, 2998, 2944, 2893, 2855, 2823, 2805, 2791, 2779, 2766, 2743, 2718]},
}

## Mina = uśmiech, brwi (-1 wściekłe, 1 smutne), zmrużenie.
const CALM := Vector3.ZERO
const ANGRY := Vector3(-0.9, -1.0, 0.2)
const HAPPY := Vector3(1.0, 0.2, 0.45)
const HURT := Vector3(-0.9, 0.8, 0.0)
const TEMPERS: Dictionary = {
	"wesoly": Vector3(0.6, 0.15, 0.25), "nerwus": Vector3(-0.35, -0.45, 0.0), "zadziorny": Vector3(0.1, -0.55, 0.15),
	"tchorz": Vector3(-0.25, 0.65, 0.0),
}
const GESTURES: Dictionary = {
	"angry": ANGRY, "stomp": ANGRY, "fist": ANGRY, "shove": ANGRY, "swat": ANGRY, "ouch": HURT, "ouch_head": HURT,
	"agree": Vector3(0.8, 0.2, 0.35), "talk_passion": Vector3(0.6, 0.3, 0.2), "hip": Vector3(-0.3, -0.4, 0.0),
	"cross": Vector3(-0.4, -0.5, 0.0), "bow": Vector3(0.5, 0.2, 0.0), "shock": Vector3(1.0, 0.9, 0.0), "short": HURT,
	"headache": Vector3(-0.9, 0.7, 0.6), "scream": Vector3(-0.6, 1.0, 0.0),
	"slap": Vector3(-0.3, -0.6, 0.1), "baton": ANGRY, "wag": Vector3(-0.35, -0.6, 0.0), "belt": Vector3(-0.15, -0.45, 0.0), "lean": Vector3(-0.1, -0.5, 0.15),
	"bribe": Vector3(0.7, 0.1, 0.25), "take": Vector3(0.7, 0.1, 0.25), "plant": Vector3(0.55, -0.35, 0.2), "salute": Vector3(0.5, 0.0, 0.1),
}
const YELLS: Array[String] = ["scream", "shock"]      ## przy tych gestach ma otwarte usta
const FAR: float = 16.0             ## dalej miny nie widać - nic nie liczymy
const GRUDGE: float = 14.0          ## tyle [s] po ostrej kwestii jeszcze się boczy
const BLINK: float = 0.17

static var _meshes: Dictionary = {}

var ped: Pedestrian
var body: Node3D                    ## czyja to twarz (stąd liczy się odległość)
var base: Vector3 = CALM            ## mina na co dzień (klientowi ustawia ją JobClient z nastroju)
var asleep: bool = false
var uneven: bool = false            ## każde oko mruga po swojemu (kamerdyner: każde jest po kim innym)
var _skins: Array[MeshInstance3D] = []
var _mina: Vector3 = CALM
var _lids: float = 0.0
var _tone: String = ""
var _say_t: float = 0.0
var _grudge: float = 0.0
var _down_t: float = 0.0
var _blink_in: float = 1.0
var _blink_t: float = 9.0
var _t: float = 0.0
var _look_t: float = 0.0
var _near: bool = false
var pace: AnimPace                  ## czy ktoś na niego patrzy
var _sent := Vector4.ZERO
var _sent_talk: float = 0.0
var _lag: float = 0.2               ## o tyle później mruga lewe oko [s]
var _sent_left: float = -1.0


static func attach(to: Pedestrian) -> PedFace:
	var f := PedFace.new()
	f.name = "Face"
	f.ped = to
	f.body = to
	f.base = TEMPERS.get(PedSocial.temper_for(to.id, to.variant), CALM)
	f.pace = AnimPace.attach(to, to.anim)
	f._start(to.model)
	to.add_child(f)
	return f


func _start(model: Node) -> void:
	_skins = skins(model)
	_t = randf() * 60.0
	_blink_in = randf_range(0.5, 5.0)


static func skins(model: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin != null:
			out.append(mi)
	return out


## Śpiący i zamrożeni (nie są Pedestrianami): zamknięte oczy na stałe.
static func shut(model: Node) -> void:
	for mi in skins(model):
		mi.set_instance_shader_parameter("face", Vector4(1.0, 0.0, 0.0, 0.0))


## Mina z nastroju klienta (0-100).
static func of_mood(mood: float) -> Vector3:
	return Vector3(clampf((mood - 52.0) / 40.0, -1.0, 1.0), -clampf((48.0 - mood) / 30.0, 0.0, 1.0), 0.4 * clampf((mood - 72.0) / 20.0, 0.0, 1.0))


## Mówi (dymek): rusza ustami i ma minę do tonu.
func say(tone: String, seconds: float) -> void:
	_tone = tone
	_say_t = seconds
	if tone == "angry":
		_grudge = GRUDGE
	elif tone == "happy":
		_grudge = 0.0


func _process(delta: float) -> void:
	_say_t = maxf(0.0, _say_t - delta)
	_grudge = maxf(0.0, _grudge - delta)
	_down_t = _down_t + delta if _lying() else 0.0
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.15
		var cam: Camera3D = Couch.eye(body.global_position)
		_near = cam != null and cam.global_position.distance_squared_to(body.global_position) < FAR * FAR and body.is_visible_in_tree() and (pace == null or pace.seen())
	if not _near:
		return
	_t += delta
	_mina = _mina.lerp(_wanted(), 1.0 - exp(-delta * 7.0))
	_lids = lerpf(_lids, _droop(), 1.0 - exp(-delta * 6.0))
	_show(Vector4(maxf(_lids, _blink(delta)), _mina.x, _mina.y, _mina.z), _jaw())
	if uneven:
		_left_eye()


func _lying() -> bool:
	return ped.state == Pedestrian.DOWN


func _tipsy() -> bool:
	return ped.drunk != null


func _talks() -> bool:
	return _say_t > 0.8 and not _lying()


## Opuszczona szczęka (0-1).
func _jaw() -> float:
	if ped != null and ped.gesture in YELLS and not _lying():
		return 0.75 + 0.25 * sin(_t * 23.0)
	return absf(sin(_t * 9.0)) * (0.55 + 0.45 * sin(_t * 3.7)) if _talks() else 0.0


func _wanted() -> Vector3:
	if asleep:
		return CALM
	if ped.state == Pedestrian.DOWN:
		return HURT
	if GESTURES.has(ped.gesture):
		return GESTURES[ped.gesture]
	if _say_t > 0.0 and _tone != "normal":
		return ANGRY if _tone == "angry" else HAPPY
	var calm: Vector3 = base + Vector3(sin(_t * 0.31), sin(_t * 0.23 + 1.0), 0.0) * 0.12
	return calm.lerp(ANGRY, 0.6 * minf(1.0, _grudge / (GRUDGE * 0.5)))


## Jak nisko wiszą powieki bez mrugania.
func _droop() -> float:
	if asleep or ped.gesture == "sleep":
		return 1.0
	if ped.state == Pedestrian.DOWN:
		return 1.0 if _down_t < 1.6 else 0.5   # najpierw go zamroczyło
	if ped.state == Pedestrian.UP:
		return 0.35
	if ped.gesture == "ouch" or ped.gesture == "ouch_head":
		return 0.8
	return ped.drunk.lids() if ped.drunk != null else 0.0


func _blink(delta: float) -> float:
	_blink_in -= delta
	_blink_t += delta
	if _blink_in <= 0.0:
		_blink_t = 0.0
		_blink_in = 0.3 if randf() < 0.12 else randf_range(1.8, 5.5)   # czasem mrugnie dwa razy
		_lag = randf_range(0.12, 0.6)
	return _closing(_blink_t)


## Jak bardzo powieka jest opuszczona `t` sekund po mrugnięciu.
func _closing(t: float) -> float:
	var time: float = BLINK * (2.2 if _tipsy() else 1.0)
	if t < 0.0 or t >= time:
		return 0.0
	return smoothstep(0.0, 0.35, t / time) * (1.0 - smoothstep(0.5, 1.0, t / time))


## Lewe oko mruga z opóźnieniem, a we śnie zostaje trochę otwarte.
func _left_eye() -> void:
	var v: float = maxf(minf(_lids, 0.62), _closing(_blink_t - _lag))
	if absf(v - _sent_left) > 0.004:
		_sent_left = v
		for mi in _skins:
			mi.set_instance_shader_parameter("lid_left", v)


func _show(v: Vector4, jaw: float) -> void:
	if (v - _sent).length_squared() > 0.00002:
		_sent = v
		for mi in _skins:
			mi.set_instance_shader_parameter("face", v)
	if absf(jaw - _sent_talk) > 0.01 or (jaw == 0.0 and _sent_talk != 0.0):
		_sent_talk = jaw
		for mi in _skins:
			mi.set_instance_shader_parameter("talk", jaw)


## Siatka z położeniem spoczynkowym w CUSTOM0 (punkt), CUSTOM1 (normalna) i CUSTOM2 (styczna).
static func fit(mi: MeshInstance3D) -> void:
	var src := mi.mesh as ArrayMesh
	if src == null or src.surface_get_format(0) & Mesh.ARRAY_FORMAT_CUSTOM0:
		return
	if not _meshes.has(src):
		var a: Array = src.surface_get_arrays(0)
		a[Mesh.ARRAY_CUSTOM0] = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array().to_float32_array()
		a[Mesh.ARRAY_CUSTOM1] = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).to_byte_array().to_float32_array()
		a[Mesh.ARRAY_CUSTOM2] = a[Mesh.ARRAY_TANGENT]
		var raw: Dictionary = RenderingServer.mesh_get_surface(src.get_rid(), 0)
		var lods: Dictionary = {}
		for l: Dictionary in raw.get("lods", []):
			var bytes: PackedByteArray = l["index_data"]
			var idx := PackedInt32Array()
			if int(raw["vertex_count"]) <= 65536:
				idx.resize(bytes.size() / 2)
				for i in idx.size():
					idx[i] = bytes.decode_u16(i * 2)
			else:
				idx = bytes.to_int32_array()
			lods[float(l["edge_length"])] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], lods,
				(Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
				| (Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
				| (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT))
		m.surface_set_material(0, src.surface_get_material(0))
		m.surface_set_name(0, src.surface_get_name(0))
		m.custom_aabb = src.custom_aabb
		_meshes[src] = m
	mi.mesh = _meshes[src]


## Wpisuje do materiału, gdzie ta postać ma oczy, brwi i usta.
static func paint(m: ShaderMaterial, skin: Skin, who: String) -> void:
	var d: Dictionary = DATA.get(who, {})
	if d.is_empty():
		return
	for i in skin.get_bind_count():
		if String(skin.get_bind_name(i)).ends_with("_Head"):
			m.set_shader_parameter("to_head", Projection(skin.get_bind_pose(i)))
	m.set_shader_parameter("mouth", d["mouth"])
	m.set_shader_parameter("mouth_gain", d["gain"])
	m.set_shader_parameter("brow", d["brow"])
	if not d.has("x"):
		return
	m.set_shader_parameter("has_eyes", true)
	m.set_shader_parameter("eye_x", _metres(d["x"]))
	m.set_shader_parameter("lid_top", _metres(d["top"]))
	m.set_shader_parameter("lid_low", _metres(d["low"]))
	for k in 2:
		var c := Color(d["lids"][k])
		m.set_shader_parameter(["lid_r", "lid_l"][k], Vector4(c.r, c.g, c.b, float(d["skin"][k])))


static func _metres(v: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for x: int in v:
		out.append(x * 0.0001)
	return out
