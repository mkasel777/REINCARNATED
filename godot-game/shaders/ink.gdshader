// Flattens the soft edges of letters to a few steps, so words read as pixels.
shader_type canvas_item;
render_mode unshaded;
varying vec4 paint;
void vertex() { paint = COLOR; }
void fragment() { float a = min(1.0, texture(TEXTURE, UV).a * 1.25); COLOR = vec4(paint.rgb, floor(a * 3.0 + 0.5) / 3.0 * paint.a); }
