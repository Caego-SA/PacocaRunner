// Sombreamento "cartoon pintado" do Paçoca Adventure.
// Rampa de luz suave, sombra puxada para o lilás, luz do céu por cima e
// rebatida quente por baixo, brilho de borda quente e um reflexo pequeno.
// Padrões procedurais opcionais (paralelepípedo, tábuas, enxaimel, listras,
// pata) evitam texturas enquanto os modelos definitivos não chegam.
// Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;

#include "res://shaders/toon.gdshaderinc"
