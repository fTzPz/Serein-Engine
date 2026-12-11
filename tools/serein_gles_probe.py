#!/usr/bin/env python3
"""Compile/link shader pairs and render a small fixture on a real GLES driver.

This is a Linux EGL pbuffer probe, not an Android-device or game-rendering test.
Mesa's surfaceless software renderer is selected unless the caller explicitly
supplies other EGL/GL environment settings. No display server is required.

Example:
  python tools/serein_gles_probe.py --vertex sample.vert --fragment sample.frag \
      --render --expect-pixel 64 128 192 255 --output validation/gles-probe.json

Python callers may reuse GLESProbe as a context manager for multiple pairs.
"""
from __future__ import annotations

import argparse
import ctypes as C
from ctypes.util import find_library
import hashlib
import json
import os
from pathlib import Path

P, I, U, F, B = C.c_void_p, C.c_int, C.c_uint, C.c_float, C.c_ubyte
EGL_NONE = 0x3038
GL_FLOAT = 0x1406
GL_INT = 0x1404
GL_BOOL = 0x8B56
GL_FLOAT_VEC2, GL_FLOAT_VEC3, GL_FLOAT_VEC4 = 0x8B50, 0x8B51, 0x8B52
GL_INT_VEC2, GL_INT_VEC3, GL_INT_VEC4 = 0x8B53, 0x8B54, 0x8B55
GL_BOOL_VEC2, GL_BOOL_VEC3, GL_BOOL_VEC4 = 0x8B57, 0x8B58, 0x8B59
GL_FLOAT_MAT2, GL_FLOAT_MAT3, GL_FLOAT_MAT4 = 0x8B5A, 0x8B5B, 0x8B5C
GL_SAMPLER_2D, GL_SAMPLER_CUBE = 0x8B5E, 0x8B60


def _flat(value):
    if isinstance(value, (list, tuple)):
        return [component for item in value for component in _flat(item)]
    return [value]


class GLESProbe:
    """Own a GLES context; each probe owns and deletes its GL resources."""

    def __init__(self, width=16, height=16, client_version=2):
        if width < 1 or height < 1 or client_version not in (2, 3):
            raise ValueError('Positive pbuffer dimensions and GLES version 2 or 3 are required')
        os.environ.setdefault('EGL_PLATFORM', 'surfaceless')
        os.environ.setdefault('LIBGL_ALWAYS_SOFTWARE', '1')
        library = find_library('EGL')
        if not library:
            raise RuntimeError('libEGL is unavailable')
        self.egl = C.CDLL(library)
        self.width, self.height = width, height
        self.display = self.context = self.surface = None
        self._functions = {}
        self._bind_egl()
        self.display = self.eglGetDisplay(None)
        major, minor = I(), I()
        if not self.eglInitialize(self.display, C.byref(major), C.byref(minor)):
            raise RuntimeError(f'eglInitialize failed: 0x{self.eglGetError():04x}')
        try:
            if not self.eglBindAPI(0x30A0):  # EGL_OPENGL_ES_API
                raise RuntimeError('Cannot bind the OpenGL ES API')
            attributes = (I * 13)(0x3033, 1, 0x3040, 4 if client_version == 2 else 0x40,
                                  0x3024, 8, 0x3023, 8, 0x3022, 8, 0x3021, 8, EGL_NONE)
            config, count = P(), I()
            if not self.eglChooseConfig(self.display, attributes, C.byref(config), 1, C.byref(count)) or count.value < 1:
                raise RuntimeError('No RGBA8 GLES pbuffer configuration is available')
            self.context = self.eglCreateContext(self.display, config, None,
                                                 (I * 3)(0x3098, client_version, EGL_NONE))
            self.surface = self.eglCreatePbufferSurface(self.display, config,
                                                        (I * 5)(0x3057, width, 0x3056, height, EGL_NONE))
            if not self.context or not self.surface or not self.eglMakeCurrent(self.display, self.surface, self.surface, self.context):
                raise RuntimeError(f'Cannot make the GLES pbuffer current: 0x{self.eglGetError():04x}')
            get_string = self.gl('glGetString', C.c_char_p, [U])
            self.driver = {
                'egl_version': f'{major.value}.{minor.value}',
                'requested_gles_client_version': client_version,
                **{name: (get_string(value) or b'').decode('utf-8', errors='replace')
                   for name, value in [('vendor', 0x1F00), ('renderer', 0x1F01),
                                       ('gl_version', 0x1F02), ('shading_language_version', 0x8B8C)]},
                'physical_android_device_tested': False,
                'game_frame_rendered': False,
            }
        except BaseException:
            self.close()
            raise

    def _bind_egl(self):
        functions = {
            'eglGetDisplay': (P, [P]), 'eglInitialize': (U, [P, C.POINTER(I), C.POINTER(I)]),
            'eglGetError': (I, []), 'eglBindAPI': (U, [U]),
            'eglChooseConfig': (U, [P, C.POINTER(I), C.POINTER(P), I, C.POINTER(I)]),
            'eglCreateContext': (P, [P, P, P, C.POINTER(I)]),
            'eglCreatePbufferSurface': (P, [P, P, C.POINTER(I)]),
            'eglMakeCurrent': (U, [P, P, P, P]), 'eglGetProcAddress': (P, [C.c_char_p]),
            'eglDestroyContext': (U, [P, P]), 'eglDestroySurface': (U, [P, P]),
            'eglTerminate': (U, [P]),
        }
        for name, (result, arguments) in functions.items():
            function = getattr(self.egl, name)
            function.restype, function.argtypes = result, arguments
            setattr(self, name, function)

    def gl(self, name, result, arguments):
        if name not in self._functions:
            address = self.eglGetProcAddress(name.encode('ascii'))
            if not address:
                raise RuntimeError('GLES entry point is unavailable: ' + name)
            self._functions[name] = C.CFUNCTYPE(result, *arguments)(address)
        return self._functions[name]

    def close(self):
        if self.display:
            self.eglMakeCurrent(self.display, None, None, None)
            if self.context:
                self.eglDestroyContext(self.display, self.context)
            if self.surface:
                self.eglDestroySurface(self.display, self.surface)
            self.eglTerminate(self.display)
        self.display = self.context = self.surface = None

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.close()

    def _get_iv(self, name, object_id, parameter):
        value = I()
        self.gl(name, None, [U, U, C.POINTER(I)])(object_id, parameter, C.byref(value))
        return value.value

    def _log(self, kind, object_id):
        length = self._get_iv('glGet' + kind + 'iv', object_id, 0x8B84)
        if length <= 1:
            return ''
        buffer, written = C.create_string_buffer(length), I()
        self.gl('glGet' + kind + 'InfoLog', None, [U, I, C.POINTER(I), P])(
            object_id, length, C.byref(written), buffer)
        return buffer.raw[:written.value].decode('utf-8', errors='replace')

    def _compile(self, path, shader_type):
        path = Path(path).resolve()
        data = path.read_bytes()
        source = data.decode('utf-8-sig').encode('utf-8')
        shader = self.gl('glCreateShader', U, [U])(shader_type)
        pointer, length = C.c_char_p(source), I(len(source))
        self.gl('glShaderSource', None, [U, I, C.POINTER(C.c_char_p), C.POINTER(I)])(
            shader, 1, C.byref(pointer), C.byref(length))
        self.gl('glCompileShader', None, [U])(shader)
        return shader, {'path': str(path), 'sha256': hashlib.sha256(data).hexdigest(),
                        'compiled': bool(self._get_iv('glGetShaderiv', shader, 0x8B81)),
                        'log': self._log('Shader', shader)}

    def _active(self, program, kind):
        count_param, length_param = (0x8B89, 0x8B8A) if kind == 'Attrib' else (0x8B86, 0x8B87)
        count = self._get_iv('glGetProgramiv', program, count_param)
        maximum = max(1, self._get_iv('glGetProgramiv', program, length_param))
        query = self.gl('glGetActive' + kind, None, [U, U, I, C.POINTER(I), C.POINTER(I), C.POINTER(U), P])
        location = self.gl('glGet' + kind + 'Location', I, [U, C.c_char_p])
        values = []
        for index in range(count):
            length, size, value_type = I(), I(), U()
            name = C.create_string_buffer(maximum)
            query(program, index, maximum, C.byref(length), C.byref(size), C.byref(value_type), name)
            values.append({'name': name.value.decode('utf-8'), 'size': size.value,
                           'type': value_type.value, 'location': location(program, name.value)})
        return values

    def _set_uniform(self, entry, value):
        floats = {GL_FLOAT: 1, GL_FLOAT_VEC2: 2, GL_FLOAT_VEC3: 3, GL_FLOAT_VEC4: 4}
        integers = {GL_INT: 1, GL_BOOL: 1, GL_INT_VEC2: 2, GL_INT_VEC3: 3, GL_INT_VEC4: 4,
                    GL_BOOL_VEC2: 2, GL_BOOL_VEC3: 3, GL_BOOL_VEC4: 4,
                    GL_SAMPLER_2D: 1, GL_SAMPLER_CUBE: 1}
        matrices = {GL_FLOAT_MAT2: 2, GL_FLOAT_MAT3: 3, GL_FLOAT_MAT4: 4}
        components = _flat(value)
        value_type, location = entry['type'], entry['location']
        if value_type in matrices:
            n = matrices[value_type]
            if len(components) != n * n * entry['size']:
                raise ValueError('Wrong matrix size for ' + entry['name'])
            array = (F * len(components))(*map(float, components))
            self.gl(f'glUniformMatrix{n}fv', None, [I, I, B, C.POINTER(F)])(
                location, entry['size'], False, array)
            return
        integer = value_type in integers
        n = (integers if integer else floats).get(value_type)
        if n is None or len(components) != n * entry['size']:
            raise ValueError('Unsupported type or wrong value count for ' + entry['name'])
        scalar = I if integer else F
        array = (scalar * len(components))(*(int(v) if integer else float(v) for v in components))
        self.gl(f'glUniform{n}' + ('iv' if integer else 'fv'), None, [I, I, C.POINTER(scalar)])(
            location, entry['size'], array)

    def _render(self, program, uniforms, texture_pixel):
        """Draw a full-coverage triangle with the standard OpenFL fixture inputs."""
        self.gl('glUseProgram', None, [U])(program)
        active_uniforms = self._active(program, 'Uniform')
        by_name = {u['name'].removesuffix('[0]'): u for u in active_uniforms}
        fixture_uniforms = {
            'openfl_Matrix': [1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1],
            'openfl_TextureSize': [1, 1], 'hasTransform': False,
            'hasColorTransform': False, 'openfl_HasColorTransform': False,
        }
        applied = {}
        for name, value in fixture_uniforms.items():
            if name in by_name:
                self._set_uniform(by_name[name], value)
                applied[name] = value
        for entry in active_uniforms:
            if entry['type'] in (GL_SAMPLER_2D, GL_SAMPLER_CUBE):
                self._set_uniform(entry, [0] * entry['size'])
        for name, value in (uniforms or {}).items():
            if name not in by_name:
                raise ValueError('Requested uniform is absent or optimized out: ' + name)
            self._set_uniform(by_name[name], value)
            applied[name] = value

        texture = U()
        self.gl('glGenTextures', None, [I, C.POINTER(U)])(1, C.byref(texture))
        buffers, enabled = [], []
        try:
            self.gl('glActiveTexture', None, [U])(0x84C0)
            self.gl('glBindTexture', None, [U, U])(0x0DE1, texture)
            parameter = self.gl('glTexParameteri', None, [U, U, I])
            for flag, value in ((0x2801, 0x2600), (0x2800, 0x2600), (0x2802, 0x812F), (0x2803, 0x812F)):
                parameter(0x0DE1, flag, value)
            pixel = (B * 4)(*texture_pixel)
            self.gl('glTexImage2D', None, [U, I, I, I, I, I, U, U, P])(
                0x0DE1, 0, 0x1908, 1, 1, 0, 0x1908, 0x1401, pixel)
            attributes = self._active(program, 'Attrib')
            for entry in attributes:
                name, location = entry['name'].lower(), entry['location']
                if 'position' in name or name in ('apos', 'a_pos', 'pos'):
                    values = [-1, -1, 0, 1, 3, -1, 0, 1, -1, 3, 0, 1]
                    width = 4
                elif 'texcoord' in name or name in ('uv', 'a_uv'):
                    values, width = [0, 0, 2, 0, 0, 2], 2
                else:
                    constant = (0, 0, 0, 0) if 'offset' in name else (1, 1, 1, 1)
                    self.gl('glVertexAttrib4f', None, [U, F, F, F, F])(location, *constant)
                    continue
                buffer = U()
                self.gl('glGenBuffers', None, [I, C.POINTER(U)])(1, C.byref(buffer))
                buffers.append(buffer)
                self.gl('glBindBuffer', None, [U, U])(0x8892, buffer)
                data = (F * len(values))(*values)
                self.gl('glBufferData', None, [U, C.c_ssize_t, P, U])(0x8892, C.sizeof(data), data, 0x88E4)
                self.gl('glEnableVertexAttribArray', None, [U])(location)
                enabled.append(location)
                self.gl('glVertexAttribPointer', None, [U, I, U, B, I, P])(
                    location, width, GL_FLOAT, False, 0, None)
            self.gl('glViewport', None, [I, I, I, I])(0, 0, self.width, self.height)
            self.gl('glDisable', None, [U])(0x0BE2)  # GL_BLEND
            self.gl('glClearColor', None, [F, F, F, F])(0, 0, 0, 0)
            self.gl('glClear', None, [U])(0x00004000)
            self.gl('glDrawArrays', None, [U, I, I])(0x0004, 0, 3)
            self.gl('glFinish', None, [])()
            sample = (B * 4)()
            self.gl('glReadPixels', None, [I, I, I, I, U, U, P])(
                self.width // 2, self.height // 2, 1, 1, 0x1908, 0x1401, sample)
            errors = []
            get_error = self.gl('glGetError', U, [])
            for _ in range(16):
                error = get_error()
                if not error:
                    break
                errors.append(f'0x{error:04x}')
            return {'fixture': 'full-coverage triangle, identity OpenFL matrix and one RGBA texel',
                    'pixel_rgba': list(sample), 'texture_rgba': list(texture_pixel),
                    'applied_uniforms': applied, 'active_attributes': attributes,
                    'active_uniforms': active_uniforms, 'gl_errors': errors}
        finally:
            for location in enabled:
                self.gl('glDisableVertexAttribArray', None, [U])(location)
            self.gl('glBindBuffer', None, [U, U])(0x8892, 0)
            for buffer in buffers:
                self.gl('glDeleteBuffers', None, [I, C.POINTER(U)])(1, C.byref(buffer))
            self.gl('glBindTexture', None, [U, U])(0x0DE1, 0)
            self.gl('glDeleteTextures', None, [I, C.POINTER(U)])(1, C.byref(texture))
            self.gl('glUseProgram', None, [U])(0)

    def probe(self, vertex, fragment, *, render=False, uniforms=None,
              texture_pixel=(255, 255, 255, 255), expected_pixel=None, tolerance=2):
        shaders, program = [], 0
        try:
            vertex_id, vertex_result = self._compile(vertex, 0x8B31)
            shaders.append(vertex_id)
            fragment_id, fragment_result = self._compile(fragment, 0x8B30)
            shaders.append(fragment_id)
            report = {'driver': self.driver, 'vertex': vertex_result, 'fragment': fragment_result,
                      'linked': False, 'link_log': '', 'passed': False}
            if not vertex_result['compiled'] or not fragment_result['compiled']:
                return report
            program = self.gl('glCreateProgram', U, [])()
            attach = self.gl('glAttachShader', None, [U, U])
            for shader in shaders:
                attach(program, shader)
            self.gl('glLinkProgram', None, [U])(program)
            report['linked'] = bool(self._get_iv('glGetProgramiv', program, 0x8B82))
            report['link_log'] = self._log('Program', program)
            report['passed'] = report['linked']
            if report['linked'] and render:
                rendered = self._render(program, uniforms, texture_pixel)
                report['render'] = rendered
                report['passed'] = not rendered['gl_errors']
                if expected_pixel is not None:
                    if len(expected_pixel) != 4:
                        raise ValueError('Expected pixel must contain RGBA values')
                    rendered['expected_rgba'] = list(expected_pixel)
                    rendered['tolerance'] = tolerance
                    rendered['pixel_matches'] = all(abs(a - b) <= tolerance for a, b in zip(rendered['pixel_rgba'], expected_pixel))
                    report['passed'] = report['passed'] and rendered['pixel_matches']
            return report
        finally:
            if program:
                self.gl('glUseProgram', None, [U])(0)
                self.gl('glDeleteProgram', None, [U])(program)
            for shader in shaders:
                self.gl('glDeleteShader', None, [U])(shader)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--vertex', type=Path, required=True)
    parser.add_argument('--fragment', type=Path, required=True)
    parser.add_argument('--render', action='store_true')
    parser.add_argument('--uniforms-json', type=Path, help='JSON object mapping active uniform names to values')
    parser.add_argument('--texture-pixel', nargs=4, type=int, default=[255, 255, 255, 255])
    parser.add_argument('--expect-pixel', nargs=4, type=int)
    parser.add_argument('--tolerance', type=int, default=2)
    parser.add_argument('--client-version', choices=[2, 3], type=int, default=2)
    parser.add_argument('--output', type=Path)
    args = parser.parse_args()
    if args.expect_pixel and not args.render:
        parser.error('--expect-pixel requires --render')
    if any(value < 0 or value > 255 for value in args.texture_pixel) or args.tolerance < 0:
        parser.error('Texture channels must be 0..255 and tolerance must be non-negative')
    uniforms = json.loads(args.uniforms_json.read_text()) if args.uniforms_json else None
    with GLESProbe(client_version=args.client_version) as probe:
        report = probe.probe(args.vertex, args.fragment, render=args.render, uniforms=uniforms,
                             texture_pixel=args.texture_pixel, expected_pixel=args.expect_pixel,
                             tolerance=args.tolerance)
    text = json.dumps(report, indent=2) + '\n'
    if args.output:
        args.output.parent.mkdir(parents=True, exist_ok=True)
        args.output.write_text(text)
    print(text, end='')
    return 0 if report['passed'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
