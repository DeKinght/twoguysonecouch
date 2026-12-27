class_name CasinoWindow
extends StaticBody3D
## Coś w kasynie do użycia na [E]: okienko kasy albo sznur w poprzek schodów. Tekst i działanie podaje ten, kto je stawia.

var text: Callable
var act: Callable


func interact_text() -> String:
	return text.call()


func interact() -> void:
	if act.is_valid():
		act.call()
