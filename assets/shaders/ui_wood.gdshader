shader_type canvas_item;
// Drewno HUD: plynne przejscie miedzy mokra i sucha wersja tego samego ksztaltu.
uniform sampler2D dry_tex : filter_nearest;
uniform float dry : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	COLOR = mix(texture(TEXTURE, UV), texture(dry_tex, UV), dry);
}
