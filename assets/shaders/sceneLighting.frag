#pragma header

uniform float shade;
uniform float light;
uniform float lightR;
uniform float lightG;
uniform float lightB;

void main() {
    vec4 pixel = flixel_texture2D(bitmap, openfl_TextureCoordv);
    vec3 color = clamp(vec3(lightR, lightG, lightB), 0.0, 1.0);
    vec3 shaded = pixel.rgb * (1.0 - clamp(shade, 0.0, 1.0));
    vec3 lit = mix(shaded, vec3(pixel.a), color * clamp(light, 0.0, 1.0));
    gl_FragColor = vec4(lit, pixel.a);
}
