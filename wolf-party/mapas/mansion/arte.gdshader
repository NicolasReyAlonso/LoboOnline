shader_type spatial;
// Todo lo que no es metal ni brilla en la mansión: textura x color del vértice x luz horneada (luz.gdshaderinc). Las lámparas del
// juego no la tocan. Como la luz horneada no sabe de dónde viene, el relieve se finge con una luz que cae de arriba, algo de lado.
render_mode unshaded;
#include "arte.gdshaderinc"
