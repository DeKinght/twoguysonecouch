class_name ComputerApp
extends Control
## Baza aplikacji na komputerze firmy (okno w ComputerScreen).
##
## Nowa aplikacja: skrypt dziedziczący po ComputerApp + wpis w ComputerScreen.APPS.
## Okno tworzy aplikację raz (build), potem tylko ją chowa i pokazuje - stan (zakładki,
## przewinięcie) zostaje do wylogowania.

var screen: ComputerScreen
var computer: JobComputer


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL


## Zbuduj interfejs (wołane raz, po dodaniu do drzewa).
func build() -> void:
	pass


## Okno właśnie się pokazało.
func on_open() -> void:
	refresh()


## Zmienił się stan zlecenia albo konta firmy.
func refresh() -> void:
	pass


## Co klatkę, gdy okno jest na wierzchu.
func tick(_delta: float) -> void:
	pass


## Esc: true = aplikacja sama obsłużyła (np. cofnęła się z podstrony), false = zamknij okno.
func handle_cancel() -> bool:
	return false
