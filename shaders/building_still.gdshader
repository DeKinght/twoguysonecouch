shader_type spatial;
// Wnętrza domów ze zleceń: to samo co building.gdshader, ale bez wiatru i wody. Shader z czasem w wierzchołkach silnik uważa za
// ruchomy i co klatkę rysowałby od nowa mapy cieni wszystkich lamp w domu.
#define STILL
#include "res://shaders/building.gdshaderinc"
