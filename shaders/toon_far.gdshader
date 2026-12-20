// Toon do fundo distante (serra, morros): igual ao toon.gdshader, mas sem a
// neblina do ambiente, que deixava as montanhas brancas; usa uma névoa
// própria mais leve. Funciona nos renderizadores mobile e gl_compatibility.
shader_type spatial;
render_mode fog_disabled;

#define TOON_FAR
#include "res://shaders/toon.gdshaderinc"
