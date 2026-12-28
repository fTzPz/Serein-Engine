package shaders;

/** Serein lighting pass for pack-owned stage layers. No screen read or extra render target. */
class DinerLighting extends ErrorHandledShader {
	@:glFragmentSource('
		#pragma header
		uniform vec4 lighting;
		uniform vec3 pulseTint;
		uniform float silhouette;
		void main() {
			vec4 tex = flixel_texture2D(bitmap, openfl_TextureCoordv);
			vec3 ink = clamp(tex.rgb / max(tex.a, 0.0001), 0.0, 1.0);
			float luma = dot(ink, vec3(0.299, 0.587, 0.114));
			vec3 dust = mix(ink, vec3(luma), 0.26) * vec3(1.02, 0.91, 0.83);
			ink = mix(ink, dust, lighting.w);
			float key = lighting.y + lighting.z;
			float exposure = max(0.0, 1.0 - lighting.x - key * silhouette);
			vec3 spill = lighting.z * pulseTint + lighting.y * vec3(1.0, 0.95, 0.78);
			vec3 rgb = ink * exposure + spill * (0.18 + 0.30 * luma) * (1.0 - silhouette);
			gl_FragColor = vec4(clamp(rgb,0.0,1.0) * tex.a, tex.a);
		}
	')
	public function new(actor:Bool) {
		super('Serein Diner');
		silhouette.value = [actor ? 0.65 : 0.08];
		lighting.value = [0.0,0.0,0.0,1.0];
		pulseTint.value = [1.0,1.0,1.0];
	}

	public function setLight(dark:Float,truck:Float,pulse:Float,haze:Float,tint:FlxColor):Void {
		if (failed) return;
		var levels = lighting.value;
		levels[0] = dark;
		levels[1] = truck;
		levels[2] = pulse;
		levels[3] = haze;
		var rgb = pulseTint.value;
		rgb[0] = tint.red / 255.0;
		rgb[1] = tint.green / 255.0;
		rgb[2] = tint.blue / 255.0;
	}
}
