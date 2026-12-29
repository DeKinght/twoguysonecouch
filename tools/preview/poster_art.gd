extends Node3D
## Scenki na plakaty z modeli z gry (przezroczyste tło) -> tools/textures/plakaty/<nazwa>.png; plakaty składa posters.py.
## xvfb-run godot --path . res://tools/preview/poster_art.tscn -- <katalog> [nazwa ...]

const M: String = "res://assets/models/%s.glb"
const NEW: String = "res://nowe_assety/%s.glb"
const NPC: String = "res://assets/characters/%s/%s.glb"

## nazwa: [rzeczy, kamera, cel, fov, słońce (obrót), kolor słońca, światło otoczenia, rozmiar obrazu]
## rzecz: [model albo "robotnik:stan:chwila", miejsce spodu, obrót (stopnie), skala do wysokości w metrach (0 = bez zmian)]
var ART: Dictionary = {
	"kanapa": [[["meble/kanapa_nawiedzona", Vector3.ZERO, Vector3(0, 0, 0), 0.0]],
			Vector3(0.0, 0.25, 3.3), Vector3(0, 0.62, 0), 42.0, Vector3(-65, 170, 0), Color(1, 0.35, 0.2), 0.35, Vector2i(1100, 800)],
	"uciekaja": [[["robotnik:run:0.2", Vector3(-0.6, 0, 0), Vector3(0, 200, 0), 0.0], ["robotnik:run:0.5", Vector3(0.6, 0, -0.4), Vector3(0, 165, 0), 0.0]],
			Vector3(0, 1.0, 4.2), Vector3(0, 0.75, 0), 34.0, Vector3(-40, 30, 0), Color(1, 0.8, 0.6), 0.6, Vector2i(900, 900)],
	"plaza": [[["meble/lezak", Vector3(0, 0, 0), Vector3(0, 40, 0), 0.0], ["meble/parasol_plazowy", Vector3(-0.75, 0, -0.55), Vector3(0, 0, 0), 0.0], ["robotnik:emote_beer:2.0", Vector3(0.95, 0, 0.1), Vector3(0, 195, 0), 0.0], ["meble/flaming", Vector3(1.7, 0, -0.6), Vector3(0, -30, 0), 0.0]],
			Vector3(0.6, 1.3, 5.2), Vector3(0.35, 0.95, 0), 34.0, Vector3(-48, 35, 0), Color(1, 0.95, 0.8), 0.7, Vector2i(1100, 1000)],
	"disco": [[["robotnik:jump:0.3", Vector3(-0.65, 0.1, 0), Vector3(0, 205, 0), 0.0], ["babcia", Vector3(0.6, 0, 0), Vector3(0, -20, 0), 1.35], ["meble/kula_disco", Vector3(0, 0, -0.9), Vector3.ZERO, 0.0], ["meble/kolumna_klubowa", Vector3(-1.45, 0, -0.5), Vector3(0, 20, 0), 0.0], ["meble/kolumna_klubowa", Vector3(1.45, 0, -0.5), Vector3(0, -20, 0), 0.0]],
			Vector3(0, 1.0, 5.4), Vector3(0, 1.0, 0), 34.0, Vector3(-35, 30, 0), Color(1, 0.75, 0.95), 0.6, Vector2i(1100, 1000)],
	"chrapie": [[["robotnik:idle:0.2", Vector3.ZERO, Vector3(0, 180, 0), 0.0]],
			Vector3(0.12, 1.25, 1.25), Vector3(0, 1.17, 0), 30.0, Vector3(-40, 30, 0), Color(1, 0.95, 0.88), 0.65, Vector2i(700, 700)],
	"ekipa": [[["furgonetka", Vector3(0, 0, -2.6), Vector3(0, 60, 0), 0.0], ["robotnik:emote_beer:2.0", Vector3(-1.35, 0, 1.3), Vector3(0, 190, 0), 0.0], ["robotnik:idle:1.0", Vector3(1.45, 0, 1.3), Vector3(0, 165, 0), 0.0], ["ekipa/kanapa_weteran", Vector3(0.05, 0, 0.95), Vector3(0, 0, 0), 0.0]],
			Vector3(-0.4, 1.5, 7.6), Vector3(0, 1.05, 0), 34.0, Vector3(-42, 30, 0), Color(1, 0.94, 0.82), 0.65, Vector2i(1200, 900)],
	"kask": [[["robotnik:carry:0.2", Vector3.ZERO, Vector3(0, 205, 0), 0.0]],
			Vector3(0, 1.1, 1.9), Vector3(0, 1.05, 0), 30.0, Vector3(-38, 40, 0), Color(1, 0.96, 0.88), 0.6, Vector2i(900, 900)],
	"niesie": [[["robotnik:carry:0.2", Vector3.ZERO, Vector3(0, 110, 0), 0.0], ["meble/lodowka_retro", Vector3(-0.62, 0.42, -0.05), Vector3(0, 65, 9), 1.45]],
			Vector3(0, 1.0, 4.2), Vector3(-0.25, 0.98, 0), 32.0, Vector3(-40, 25, 0), Color(1, 0.95, 0.86), 0.6, Vector2i(1000, 1100)],
	"taniec": [[["robotnik:carry:0.2", Vector3.ZERO, Vector3(-9, 100, 0), 0.0], ["meble/lodowka_retro", Vector3(-0.66, 0.02, 0.0), Vector3(0, 40, -14), 1.62]],
			Vector3(0, 1.0, 4.2), Vector3(-0.25, 0.85, 0), 32.0, Vector3(-40, 25, 0), Color(1, 0.9, 0.85), 0.6, Vector2i(1000, 1000)],
	"dostawa": [[["furgonetka", Vector3.ZERO, Vector3(0, 50, 0), 0.0]],
			Vector3(0, 2.2, 13.0), Vector3(0, 1.3, 0), 34.0, Vector3(-42, 35, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1200, 900)],
	"paczki": [[["NEW/box_taped", Vector3(-0.55, 0, 0), Vector3(0, 20, 0), 0.62], ["NEW/box_open", Vector3(0.35, 0, 0.1), Vector3(0, -25, 0), 0.55], ["NEW/box_taped", Vector3(-0.4, 0.62, 0), Vector3(0, -14, 0), 0.42], ["NEW/traffic_cone", Vector3(1.05, 0, 0.2), Vector3.ZERO, 0.6]],
			Vector3(0, 1.0, 4.0), Vector3(0.15, 0.5, 0), 30.0, Vector3(-42, 35, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1000, 700)],
	"szef": [[["grubas", Vector3.ZERO, Vector3(0, 0, 0), 1.6]],
			Vector3(0, 1.42, 1.5), Vector3(0, 1.34, 0), 26.0, Vector3(-25, 50, 0), Color(1, 0.9, 0.8), 0.4, Vector2i(900, 900)],
	"wypadek": [[["robotnik:fall:0.5", Vector3(0.6, 0.35, 0.5), Vector3(0, 120, 0), 0.0], ["NEW/sofa_brown", Vector3(-0.55, 0.45, 0), Vector3(8, 15, -32), 0.75], ["NEW/box_open", Vector3(1.25, 0, 0.2), Vector3(0, 30, 0), 0.5], ["meble/lampa_stojaca", Vector3(-1.5, 0.2, 0.1), Vector3(0, 0, 38), 1.3], ["NEW/traffic_cone", Vector3(-1.2, 0, 0.7), Vector3(0, 0, 0), 0.45]],
			Vector3(0, 1.2, 5.6), Vector3(0, 0.75, 0), 32.0, Vector3(-42, 30, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1200, 800)],
	"miss": [[["meble/sofa_pastelowa", Vector3.ZERO, Vector3(0, 18, 0), 0.0], ["NEW/plant_monstera", Vector3(1.35, 0, -0.5), Vector3.ZERO, 1.2], ["meble/lampa_stojaca", Vector3(-1.35, 0, -0.4), Vector3.ZERO, 0.0]],
			Vector3(0, 1.3, 5.4), Vector3(0, 0.75, 0), 32.0, Vector3(-42, 30, 0), Color(1, 0.94, 0.86), 0.65, Vector2i(1200, 800)],
	"woda": [[["NEW/water_cooler", Vector3.ZERO, Vector3(0, 22, 0), 1.3]],
			Vector3(0, 0.9, 3.4), Vector3(0, 0.66, 0), 30.0, Vector3(-40, 35, 0), Color(1, 0.96, 0.88), 0.65, Vector2i(700, 1000)],
	"kamera": [[["sklep/kamera", Vector3.ZERO, Vector3(0, -72, 0), 0.0]],
			Vector3(0, 0.0, 1.5), Vector3(0, 0.15, 0.1), 26.0, Vector3(-40, 35, 0), Color(1, 0.96, 0.88), 0.65, Vector2i(700, 700)],
	"buty": [[["ekipa/polka_na_buty", Vector3.ZERO, Vector3(0, 12, 0), 0.0]],
			Vector3(0, 0.7, 2.6), Vector3(0, 0.3, 0), 32.0, Vector3(-40, 35, 0), Color(1, 0.96, 0.88), 0.65, Vector2i(900, 600)],
	"pianino": [[["meble/pianino", Vector3(0, 0.15, 0), Vector3(0, 25, 10), 1.3], ["robotnik:carry:0.2", Vector3(1.05, 0, 0.35), Vector3(0, 110, 0), 0.0]],
			Vector3(0, 1.0, 5.4), Vector3(0.2, 0.8, 0), 30.0, Vector3(-40, 30, 0), Color(1, 0.95, 0.86), 0.65, Vector2i(1000, 800)],
	"lodowka": [[["meble/lodowka_retro", Vector3.ZERO, Vector3(0, 24, 0), 0.0]],
			Vector3(0, 1.1, 5.0), Vector3(0, 0.86, 0), 26.0, Vector3(-40, 35, 0), Color(1, 0.96, 0.88), 0.65, Vector2i(600, 900)],
	"lozko": [[["ekipa/lozko_z_palet", Vector3.ZERO, Vector3(0, 22, 0), 0.0]],
			Vector3(0, 1.1, 4.4), Vector3(0, 0.3, 0), 30.0, Vector3(-42, 30, 0), Color(1, 0.95, 0.86), 0.65, Vector2i(1000, 600)],
	"prycza": [[["ekipa/lozko_pietrowe_a", Vector3.ZERO, Vector3(0, 28, 0), 0.0]],
			Vector3(0, 1.3, 5.4), Vector3(0, 0.88, 0), 28.0, Vector3(-42, 30, 0), Color(1, 0.95, 0.86), 0.65, Vector2i(900, 800)],
	"we_dwoch": [[["robotnik:carry:0.2", Vector3(-1.15, 0, 0), Vector3(0, -80, 0), 0.0], ["robotnik:carry:0.2", Vector3(1.15, 0, 0), Vector3(0, 80, 0), 0.0], ["NEW/sofa_brown", Vector3(0, 0.45, 0), Vector3(0, 0, 4), 0.66]],
			Vector3(0, 1.0, 5.2), Vector3(0, 0.75, 0), 32.0, Vector3(-42, 30, 0), Color(1, 0.94, 0.84), 0.65, Vector2i(1100, 700)],
	"logo": [[["robotnik:emote_logo_l:0.5", Vector3(-1.23, 0, 0), Vector3(0, -90, 0), 0.0], ["robotnik:emote_logo_p:0.5", Vector3(1.23, 0, 0), Vector3(0, 90, 0), 0.0], ["ekipa/kanapa_weteran", Vector3(0, 0.44, 0), Vector3(0, 0, 0), 0.0]],
			Vector3(0, 1.15, 6.4), Vector3(0, 0.76, 0), 30.0, Vector3(-42, 30, 0), Color(1, 0.94, 0.84), 0.65, Vector2i(2000, 1200)],
	"koszyki": [[["sklep/koszyki", Vector3.ZERO, Vector3(0, 25, 0), 0.0]],
			Vector3(0, 1.0, 2.6), Vector3(0, 0.28, 0), 28.0, Vector3(-42, 30, 0), Color(1, 0.95, 0.86), 0.65, Vector2i(700, 700)],
	# --- kasyno (tools/textures/kasyno.py) ---
	"ks_kanapa": [[["kasyno/zlota_kanapa", Vector3.ZERO, Vector3(0, 30, 0), 0.0]],
			Vector3(0, 2.1, 4.9), Vector3(0, 0.40, 0), 28.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(1100, 700)],
	"ks_kaczka": [[["sprzet/kaczka_wabik", Vector3.ZERO, Vector3(0, -42, 0), 1.0]],
			Vector3(0, 0.75, 4.0), Vector3(0, 0.48, 0), 24.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 800)],
	"ks_karton": [[["NEW/box_taped", Vector3.ZERO, Vector3(0, 32, 0), 0.8]],
			Vector3(0, 1.35, 3.8), Vector3(0, 0.38, 0), 26.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 800)],
	"ks_paczek": [[["kasyno/paczek", Vector3.ZERO, Vector3(0, 24, 0), 1.0]],
			Vector3(0, 0.62, 4.0), Vector3(0, 0.5, 0), 20.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 800)],
	"ks_kask": [[["kasyno/kask", Vector3.ZERO, Vector3(0, 28, 0), 0.62]],
			Vector3(0, 1.35, 3.8), Vector3(0, 0.27, 0), 22.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 700)],
	"ks_fotel": [[["meble/fotel_uszak", Vector3.ZERO, Vector3(0, 24, 0), 1.0]],
			Vector3(0, 1.0, 5.0), Vector3(0, 0.5, 0), 22.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(900, 900)],
	"ks_lodowka": [[["meble/lodowka_retro", Vector3.ZERO, Vector3(0, 24, 0), 1.25]],
			Vector3(0, 1.0, 5.0), Vector3(0, 0.625, 0), 22.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(900, 900)],
	"ks_pianino": [[["meble/pianino", Vector3.ZERO, Vector3(0, 24, 0), 1.0]],
			Vector3(0, 1.0, 5.0), Vector3(0, 0.5, 0), 26.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(900, 900)],
	"ks_szafa": [[["meble/szafa_dwudrzwiowa", Vector3.ZERO, Vector3(0, 24, 0), 1.3]],
			Vector3(0, 1.0, 5.0), Vector3(0, 0.65, 0), 22.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(900, 900)],
	"ks_tesciowa": [[["npc:babcia:Stand_Talking_Angry:1.0", Vector3.ZERO, Vector3(0, -8, 0), 0.0]],
			Vector3(0, 1.12, 2.3), Vector3(0, 1.00, 0), 34.0, Vector3(-30, -35, 0), Color(1, 0.86, 0.74), 0.55, Vector2i(900, 1000)],
	"ks_babcia": [[["npc:babcia:Walking:0.3", Vector3.ZERO, Vector3(0, 68, 0), 0.0]],
			Vector3(0, 0.9, 4.2), Vector3(0, 0.66, 0), 26.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 1000)],
	"ks_zenon": [[["npc:wazniak:Talk_with_Right_Hand_Open:1.0", Vector3.ZERO, Vector3(0, 10, 0), 0.0]],
			Vector3(0, 1.0, 3.6), Vector3(0, 0.95, 0), 30.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(900, 1000)],
	"ks_wygrana": [[["robotnik:emote_cash:1.6", Vector3(-0.62, 0, 0), Vector3(0, 195, 0), 0.0], ["robotnik:emote_dance:2.3:1", Vector3(0.62, 0, -0.15), Vector3(0, 165, 0), 0.0]],
			Vector3(0, 1.0, 4.4), Vector3(0, 0.82, 0), 32.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(1100, 1000)],
	"ks_twarz": [[["robotnik:idle:0.2", Vector3.ZERO, Vector3(0, 188, 0), 0.0]],
			Vector3(0.1, 1.24, 1.75), Vector3(0, 1.14, 0), 30.0, Vector3(-32, 35, 0), Color(1, 0.93, 0.84), 0.65, Vector2i(800, 900)],
	"ks_dama": [[["npc:babcia:Idle_3:1.0", Vector3.ZERO, Vector3(0, 6, 0), 0.0]],
			Vector3(0, 1.10, 1.75), Vector3(0, 1.04, 0), 30.0, Vector3(-32, 35, 0), Color(1, 0.93, 0.84), 0.65, Vector2i(800, 900)],
	"ks_krol": [[["npc:wazniak:Idle_3:1.0", Vector3.ZERO, Vector3(0, -6, 0), 0.0]],
			Vector3(0, 1.26, 1.75), Vector3(0, 1.20, 0), 30.0, Vector3(-32, 35, 0), Color(1, 0.93, 0.84), 0.65, Vector2i(800, 900)],
	"ks_betoniarka": [[["robotnik:carry:0.2", Vector3.ZERO, Vector3(0, 205, 0), 0.0]],
			Vector3(0, 1.0, 3.2), Vector3(0, 0.85, 0), 30.0, Vector3(-42, 32, 0), Color(1, 0.95, 0.86), 0.62, Vector2i(800, 900)],
	# --- plansze i obrazy do domów ze zleceń (dressing_art.py) ---
	"masa": [[["npc:kark:Proud_Strut:0.3", Vector3.ZERO, Vector3(0, 18, 0), 0.0], ["meble/hantel_60", Vector3(-0.75, 0, 0.35), Vector3(0, 40, 0), 0.0], ["meble/kettlebell", Vector3(0.75, 0, 0.35), Vector3(0, -20, 0), 0.0]],
			Vector3(0, 1.0, 4.4), Vector3(0, 0.80, 0), 34.0, Vector3(-38, 38, 0), Color(1, 0.92, 0.8), 0.55, Vector2i(1200, 1200)],
	"bestia": [[["npc:grubas:Angry_Stomp:0.7", Vector3(0, 0, 0), Vector3(0, -12, 0), 0.0], ["meble/sztanga", Vector3(0, 0, 0.75), Vector3(0, 8, 0), 0.0]],
			Vector3(0, 0.7, 4.6), Vector3(0, 0.75, 0), 30.0, Vector3(-30, 45, 0), Color(1, 0.85, 0.65), 0.5, Vector2i(1200, 1100)],
	"wanda": [[["npc:babcia:Talk_Passionately:1.1", Vector3(0, 0.62, -0.3), Vector3(0, 0, 0), 0.0], ["meble/konsola_dj", Vector3(0, 0, 0.45), Vector3(0, 0, 0), 0.0], ["meble/kolumna_klubowa", Vector3(-1.35, 0, -0.3), Vector3(0, 18, 0), 0.0], ["meble/kolumna_klubowa", Vector3(1.35, 0, -0.3), Vector3(0, -18, 0), 0.0]],
			Vector3(0, 1.5, 5.4), Vector3(0, 0.98, 0), 34.0, Vector3(-35, 30, 0), Color(1, 0.8, 0.95), 0.6, Vector2i(1200, 1000)],
	"rock": [[["npc:ziomek:Talk_with_Hands_Open:0.9", Vector3(-0.2, 0, 0), Vector3(0, 14, 0), 0.0], ["meble/gitara", Vector3(0.62, 0, 0.3), Vector3(0, -15, -10), 1.15], ["meble/kolumna_klubowa", Vector3(-1.05, 0, -0.5), Vector3(0, 24, 0), 0.0]],
			Vector3(0, 0.9, 4.8), Vector3(-0.1, 0.85, 0), 32.0, Vector3(-32, -40, 0), Color(1, 0.86, 0.7), 0.5, Vector2i(1100, 1100)],
	"jednorozec": [[["meble/jednorozec", Vector3(0, 0, 0), Vector3(26, 62, 0), 0.0]],
			Vector3(0, 0.9, 4.6), Vector3(0, 0.75, 0), 30.0, Vector3(-38, 35, 0), Color(1, 0.95, 0.9), 0.65, Vector2i(1100, 1100)],
	"ceo": [[["npc:nerd:Talk_with_Hands_Open:1.2", Vector3(0, 0, 0), Vector3(0, 10, 0), 0.0], ["meble/drukarka", Vector3(0.85, 0, -0.1), Vector3(0, -24, 0), 0.0]],
			Vector3(0.2, 1.0, 4.4), Vector3(0.25, 0.8, 0), 30.0, Vector3(-38, 35, 0), Color(1, 0.95, 0.9), 0.65, Vector2i(1100, 1100)],
	"tyka": [[["meble/skrzynia_tykajaca", Vector3(-0.45, 0, 0), Vector3(0, 24, 0), 0.0], ["meble/skrzynia_ciekaca", Vector3(0.62, 0, -0.35), Vector3(0, -18, 0), 0.0]],
			Vector3(0, 1.3, 4.2), Vector3(0.05, 0.45, 0), 30.0, Vector3(-38, 35, 0), Color(0.85, 0.95, 1), 0.55, Vector2i(1200, 900)],
	"szczeka": [[["meble/skrzynia_szczekajaca", Vector3(0, 0, 0), Vector3(0, 28, 0), 0.0]],
			Vector3(0, 1.1, 3.6), Vector3(0, 0.42, 0), 30.0, Vector3(-38, 35, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1000, 900)],
	"naprzod": [[["robotnik:emote_beer:0.9", Vector3(0, 0, 0), Vector3(0, 205, 0), 0.0]],
			Vector3(0, 0.75, 2.6), Vector3(0, 1.0, 0), 34.0, Vector3(-30, 45, 0), Color(1, 0.9, 0.78), 0.5, Vector2i(1000, 1100)],
	"tokarka": [[["meble/tokarka_stolowa", Vector3(0, 0, 0), Vector3(0, 20, 0), 0.0], ["robotnik:carry:0.2", Vector3(0.95, 0, -0.15), Vector3(0, 115, 0), 0.0]],
			Vector3(0.2, 1.1, 4.6), Vector3(0.35, 0.72, 0), 30.0, Vector3(-38, 35, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1200, 1000)],
	"pingwin": [[["meble/pingwin_roman", Vector3(-0.35, 0, 0.1), Vector3(0, 14, 0), 0.0], ["meble/skrzynka_ryb", Vector3(0.55, 0, 0), Vector3(0, -28, 0), 0.0]],
			Vector3(0, 0.8, 3.4), Vector3(0.05, 0.36, 0), 30.0, Vector3(-38, 35, 0), Color(0.95, 0.98, 1), 0.65, Vector2i(1100, 1000)],
	"zwierzaki": [[["meble/akwarium_kula", Vector3(0.05, 0, 0.45), Vector3(0, 0, 0), 0.0], ["meble/klatka_chomik", Vector3(-0.75, 0, 0), Vector3(0, 22, 0), 0.0], ["meble/buda_willa", Vector3(0.85, 0, -0.35), Vector3(0, -24, 0), 0.0]],
			Vector3(0, 1.2, 4.2), Vector3(0.05, 0.38, 0), 32.0, Vector3(-38, 35, 0), Color(1, 0.96, 0.9), 0.65, Vector2i(1200, 900)],
	"papuga": [[["meble/klatka_papuga", Vector3(0, 0, 0), Vector3(0, 16, 0), 0.0]],
			Vector3(0, 0.9, 3.8), Vector3(0, 0.62, 0), 28.0, Vector3(-38, 35, 0), Color(1, 0.96, 0.9), 0.65, Vector2i(900, 1200)],
	"aniol": [[["meble/aniol_znudzony", Vector3(0, 0, 0), Vector3(0, 14, 0), 0.0], ["meble/wieniec", Vector3(0.85, 0, 0.15), Vector3(0, -22, 0), 0.0]],
			Vector3(0, 0.9, 4.2), Vector3(0.15, 0.55, 0), 30.0, Vector3(-38, 35, 0), Color(1, 0.96, 0.92), 0.6, Vector2i(1100, 1000)],
	"duch": [[["npc:babcia:Talk_with_Hands_Open:1.0", Vector3(-0.35, 0, 0), Vector3(0, 16, 0), 0.0], ["meble/duch", Vector3(0.7, 0.15, -0.1), Vector3(0, -20, 0), 1.3]],
			Vector3(0, 1.0, 4.4), Vector3(0.1, 0.75, 0), 32.0, Vector3(-38, 35, 0), Color(0.85, 0.95, 1), 0.6, Vector2i(1100, 1100)],
	"zlom": [[["meble/pralka_ladowana", Vector3(-0.7, 0, 0), Vector3(0, 26, 0), 0.0], ["NEW/tires_stack", Vector3(0.62, 0, 0.1), Vector3(0, 0, 0), 0.75], ["meble/mikrofala_retro", Vector3(-0.7, 0.86, 0), Vector3(0, -14, 6), 0.0]],
			Vector3(0, 1.2, 4.4), Vector3(0, 0.55, 0), 32.0, Vector3(-38, 35, 0), Color(1, 0.94, 0.84), 0.6, Vector2i(1100, 1000)],
	"o_konik": [[["meble/jednorozec", Vector3(0, 0, 0), Vector3(0, 72, 0), 0.0]],
			Vector3(0, 0.8, 4.6), Vector3(0, 0.68, 0), 28.0, Vector3(-22, -60, 0), Color(1, 0.78, 0.5), 0.55, Vector2i(1000, 1000)],
	"o_swierki": [[["decor/drzewo_swierk", Vector3(-2.0, 0, 0), Vector3.ZERO, 6.0], ["decor/drzewo_swierk", Vector3(1.6, 0, -1.5), Vector3(0, 90, 0), 4.6]],
			Vector3(0, 2.0, 14.0), Vector3(0, 2.8, 0), 34.0, Vector3(-22, -60, 0), Color(1, 0.78, 0.5), 0.5, Vector2i(1000, 1000)],
	"o_lodka": [[["decor/lodka_a", Vector3(0, 0, 0), Vector3(0, 62, 0), 0.0]],
			Vector3(0, 1.8, 9.0), Vector3(0, 0.6, 0), 34.0, Vector3(-35, 40, 0), Color(1, 0.95, 0.85), 0.6, Vector2i(1200, 900)],
	"o_martwa": [[["meble/wazon", Vector3(-0.32, 0, -0.1), Vector3.ZERO, 0.62], ["NEW/pizza_boxes", Vector3(0.28, 0, 0.05), Vector3(0, 24, 0), 0.22], ["NEW/radio_retro", Vector3(0.30, 0.22, 0.02), Vector3(0, -16, 0), 0.24]],
			Vector3(0, 0.55, 2.3), Vector3(0, 0.27, 0), 28.0, Vector3(-28, 62, 0), Color(1, 0.88, 0.66), 0.32, Vector2i(1000, 900)],
	"o_kwiat": [[["NEW/plant_fern", Vector3(0, 0, 0), Vector3(0, 20, 0), 0.0]],
			Vector3(0, 0.9, 3.4), Vector3(0, 0.42, 0), 26.0, Vector3(-30, 55, 0), Color(1, 0.92, 0.75), 0.45, Vector2i(1000, 1000)],
	"o_rodzina": [[["grubas", Vector3(-0.42, 0, -0.1), Vector3(0, 8, 0), 1.45], ["babcia", Vector3(0.36, 0, 0), Vector3(0, -8, 0), 1.2], ["nerd", Vector3(1.05, 0, -0.15), Vector3(0, -14, 0), 1.35], ["ziomek", Vector3(-1.1, 0, -0.15), Vector3(0, 14, 0), 1.35]],
			Vector3(0, 1.15, 4.6), Vector3(0, 0.88, 0), 32.0, Vector3(-35, 30, 0), Color(1, 1, 1), 0.65, Vector2i(1200, 1000)],
	"o_ekipa": [[["robotnik:idle:0.2", Vector3(-0.62, 0, 0.1), Vector3(0, 194, 0), 0.0], ["robotnik:idle:1.4", Vector3(0.62, 0, 0.1), Vector3(0, 166, 0), 0.0], ["ekipa/kanapa_weteran", Vector3(0, 0, -0.9), Vector3.ZERO, 0.0]],
			Vector3(0, 1.15, 4.8), Vector3(0, 0.75, 0), 32.0, Vector3(-35, 30, 0), Color(1, 1, 1), 0.65, Vector2i(1200, 1000)],
	"o_pingwin": [[["meble/pingwin_roman", Vector3(0, 0, 0), Vector3(0, 24, 0), 0.0]],
			Vector3(0, 0.62, 2.1), Vector3(0, 0.44, 0), 26.0, Vector3(-28, 58, 0), Color(1, 0.9, 0.72), 0.38, Vector2i(1000, 1000)],
	"o_tesciowa": [[["babcia", Vector3.ZERO, Vector3(0, -14, 0), 1.35]],
			Vector3(0, 1.12, 1.55), Vector3(0, 1.05, 0), 30.0, Vector3(-28, 58, 0), Color(1, 0.88, 0.7), 0.36, Vector2i(1000, 1000)],
	"o_szef": [[["grubas", Vector3.ZERO, Vector3(0, 16, 0), 1.6]],
			Vector3(0, 1.42, 1.7), Vector3(0, 1.24, 0), 32.0, Vector3(-28, 58, 0), Color(1, 0.88, 0.7), 0.36, Vector2i(1000, 1000)],
	"o_influ": [[["influ", Vector3.ZERO, Vector3(0, 14, 0), 1.6]],
			Vector3(0, 1.40, 1.95), Vector3(0, 1.27, 0), 30.0, Vector3(-28, 40, 0), Color(1, 0.94, 0.92), 0.62, Vector2i(1000, 1000)],
	"o_gwiazda": [[["czarnababa", Vector3.ZERO, Vector3(0, 12, 0), 1.6]],
			Vector3(0, 1.40, 1.75), Vector3(0, 1.28, 0), 30.0, Vector3(-28, 40, 0), Color(1, 0.92, 0.9), 0.62, Vector2i(1000, 1000)],
}


const LOOKS: Array[Dictionary] = [{},
	{"skin": "8a5333", "hair": "17120f", "hat": "2b6fd0", "shirt": 3, "shirt_a": "149aa0", "shirt_b": "f070ac", "pants_a": "c2a56b", "boots": "f6f3ec"}]


var shapes: bool = false   ## zawsze rób też zdjęcie kształtu (kontury wewnętrzne)


func _ready() -> void:
	var args: Array = Array(OS.get_cmdline_user_args())
	var out: String = args.pop_front()
	for name_: String in (args if not args.is_empty() else ART.keys()):
		await _shoot(name_, ART[name_], out)
	get_tree().quit()


func _shoot(name_: String, a: Array, out: String) -> void:
	var vp := SubViewport.new()
	vp.size = a[7]
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_8X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(vp)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.85, 0.88, 0.95)
	env.environment.ambient_light_energy = a[6]
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.light_energy = 1.35
	sun.light_color = a[5]
	sun.rotation_degrees = a[4]
	vp.add_child(sun)
	for t: Array in a[0]:
		_add(vp, t)
	var cam := Camera3D.new()
	cam.fov = a[3]
	vp.add_child(cam)
	cam.position = a[1]
	cam.look_at(a[2])
	cam.current = true
	for i in 6:
		await get_tree().process_frame
	vp.get_texture().get_image().save_png(out.path_join(name_ + ".png"))
	if name_ == "logo" or shapes:   # drugie zdjęcie: same kierunki ścianek - z nich firma.py rysuje kontury wewnętrzne
		var shape := ShaderMaterial.new()
		shape.shader = Shader.new()
		shape.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled; void fragment() { ALBEDO = pow(NORMAL * 0.5 + 0.5, vec3(2.2)); }"
		for node: Node in vp.find_children("*", "GeometryInstance3D", true, false):
			(node as GeometryInstance3D).material_override = shape
		for i in 4:
			await get_tree().process_frame
		vp.get_texture().get_image().save_png(out.path_join(name_ + "_ksztalt.png"))
	vp.free()


func _add(vp: Node, t: Array) -> void:
	var holder := Node3D.new()
	vp.add_child(holder)
	var path: String = t[0]
	if path.begins_with("robotnik:"):
		var p: PackedStringArray = path.split(":")
		var man := CharacterModel.new()
		holder.add_child(man)
		man.setup(0)
		if p.size() > 3:  # czwarty człon: strój z LOOKS
			man.set_outfit(WorkerLook.outfit(LOOKS[int(p[3])]))
		man.ragdoll.process_mode = Node.PROCESS_MODE_DISABLED
		if p[1].begins_with("emote_logo"):
			man.update_state(0.0, 0.0, true, false, false, false)
			man.play_emote(p[1].trim_prefix("emote_"))
			for i in 30:
				man.motion.advance(0.05)
			man.motion.seek_emote(float(p[2]))
		elif p[1].begins_with("gest_"):   # ruch liczony od początku, żeby ręce zdążyły dojść do pozy
			man.update_state(0.0, 0.0, true, false, false, false)
			man.play_emote(p[1].trim_prefix("gest_"))
			for i in int(float(p[2]) / 0.05):
				man.motion.advance(0.05)
		else:
			man.play_state(p[1])
			man.anim.advance(0.5)
			man.anim.seek(float(p[2]), true)
			man.anim.pause()
	elif path.begins_with("npc:"):   # npc:postać:animacja:chwila
		var q: PackedStringArray = path.split(":")
		var who: Node3D = (load(NPC % [q[1], q[1]]) as PackedScene).instantiate()
		holder.add_child(who)
		who.scale *= 0.8
		var player: AnimationPlayer = who.find_children("*", "AnimationPlayer", true, false)[0]
		player.play(q[2])
		player.seek(float(q[3]), true)
		player.pause()
	elif path == "furgonetka":
		var van: RigidBody3D = (load("res://scenes/vehicles/van.tscn") as PackedScene).instantiate()
		van.freeze = true
		holder.add_child(van)
		var low: float = GearFx.mesh_bounds(van).position.y
		van.position.y = -low
		van.process_mode = Node.PROCESS_MODE_DISABLED
	else:
		var file: String = NEW % path.trim_prefix("NEW/") if path.begins_with("NEW/") else (M % path if "/" in path else NPC % [path, path])
		var node: Node3D = (load(file) as PackedScene).instantiate()
		holder.add_child(node)
		var b: AABB = GearFx.mesh_bounds(node)
		var k: float = t[3] / b.size.y if t[3] > 0.0 else 1.0
		node.scale *= k
		node.position = -Vector3(b.get_center().x, b.position.y, b.get_center().z) * k
	holder.position = t[1]
	holder.rotation_degrees = t[2]
