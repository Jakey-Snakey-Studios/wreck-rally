shader_type canvas_item;
// Draws a texture's silhouette in one colour (the web game's W3.dark(): source-in fill with #0d0b0a).
uniform vec4 col : hint_color = vec4(0.051, 0.043, 0.039, 1.0);
void fragment() {
	COLOR = vec4(col.rgb, col.a * texture(TEXTURE, UV).a * MODULATE.a);
}
