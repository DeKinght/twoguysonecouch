class_name ComputerApp
extends Control
## Baza aplikacji na komputerze firmy (okno w ComputerScreen).
##
## Nowa aplikacja: skrypt dziedziczący po ComputerApp + wpis w ComputerScreen.APPS.
## Okno tworzy aplikację raz (build), potem tylko ją chowa i pokazuje - stan (zakładki,
## przewinięcie) zostaje do wylogowania.

var screen: ComputerScreen
var computer: JobComputer
var app_id: String = ""

const HEAD_H: float = 76.0


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## Jedyny pasek okna: ikona, tytuł, a po prawej krzyżyk (dokłada je close_box na końcu). Zwraca wiersz na resztę.
## Aplikacja, która go używa, ma w ComputerScreen.APPS "head": true.
func header(into: Control, color: Color, title: String, icon: Control = null) -> HBoxContainer:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", ComputerScreen.box(color, 14, 0, true))
	bar.custom_minimum_size.y = HEAD_H
	into.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	bar.add_child(ComputerScreen.padded(row, 24, 0))
	if icon == null and screen != null:
		icon = DesktopIcon.make_tile(ComputerScreen.app_info(app_id), 50.0)
	if icon != null:
		row.add_child(icon)
	row.add_child(JobsApp._text(title, 34, Color(1.0, 0.95, 0.86), true))
	return row


## Zamknięcie okna. Bez komputera (podglądy) nic nie dokłada.
func close_box(row: HBoxContainer) -> void:
	if screen == null:
		return
	row.add_child(JobsApp._gap(8))
	screen.add_close(row)


## Zbuduj interfejs (wołane raz, po dodaniu do drzewa).
func build() -> void:
	pass


## Okno właśnie się pokazało.
func on_open() -> void:
	refresh()


## Zmienił się stan zlecenia albo konta firmy.
func refresh() -> void:
	pass


## Jak refresh(), ale w trakcie uruchamiania systemu: dużo kart układa po jednej na klatkę, żeby otwarcie okna nie zacięło gry.
func catch_up() -> void:
	refresh()


## Co klatkę, gdy okno jest na wierzchu.
func tick(_delta: float) -> void:
	pass


## Esc: true = aplikacja sama obsłużyła (np. cofnęła się z podstrony), false = zamknij okno.
func handle_cancel() -> bool:
	return false
