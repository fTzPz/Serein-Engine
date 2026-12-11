#!/usr/bin/env python3
"""Check generated Codename camera helpers with real OpenFL and strict GLES2.

Pixel rectangles use the upstream Codename contract. Fixtures verify an offset
viewport inside a larger texture, inverse UV mapping, zero-rectangle fallback,
texture sampling and authored helper preservation. This does not run a game.
"""
from pathlib import Path
import sys
import test_mobile_shader_gles as gpu


def main():
    gpu.CASES = [
        {
            'name': 'camera-crop-and-inverse',
            'fragment': '''uniform vec2 openfl_TextureSize=vec2(16.0,8.0);
uniform vec4 _camSize=vec4(4.0,2.0,8.0,4.0);
void main(){
 vec2 uv=getCamPos(vec2(0.375,0.375));
 vec2 original=camToOg(uv);
 gl_FragColor=vec4(uv,original.x,1.0);
}
''',
            'expected_pixel': [64, 64, 96, 255],
        },
        {
            'name': 'camera-zero-rectangle-fallback',
            'fragment': '''#pragma header
void main(){
 vec2 uv=getCamPos(vec2(0.25,0.5));
 vec2 original=camToOg(uv);
 gl_FragColor=vec4(uv,original.y,1.0);
}
''',
            'expected_pixel': [64, 128, 128, 255],
        },
        {
            'name': 'camera-texture-and-map',
            'fragment': '''#pragma header
uniform vec4 _camSize=vec4(0.25,0.25,0.5,0.5);
void main(){
 vec2 uv=getCamPos(openfl_TextureCoordv);
 gl_FragColor=textureCam(bitmap,uv)*map(5.0,0.0,10.0,0.0,1.0);
}
''',
            'expected_pixel': [128, 128, 128, 128],
        },
        {
            'name': 'authored-map-is-preserved',
            'fragment': '''#pragma header
float map(float value,float low,float high,float outLow,float outHigh){return 0.75;}
void main(){gl_FragColor=vec4(map(0.0,0.0,1.0,0.0,1.0));}
''',
            'expected_pixel': [191, 191, 191, 191],
        },
    ]
    if '--output-dir' not in sys.argv:
        sys.argv += ['--output-dir', str(Path(__file__).resolve().parents[1] / 'validation/graphics-build20006/camera-helpers/gles-inputs')]
    return gpu.main()


if __name__ == '__main__':
    raise SystemExit(main())
