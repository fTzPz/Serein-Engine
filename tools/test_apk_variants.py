#!/usr/bin/env python3
"""Exercise the cross-package checks without requiring a signing key."""
import unittest
from android_config import selected_abis
from build_apk_variants import validate


class Variants(unittest.TestCase):
    def setUp(self):
        self.reports = {}
        for name in ['Universal', 'arm64-v8a', 'armeabi-v7a']:
            libs = {abi: {'libApplicationMain.so': {'sha256': abi + '-digest'}}
                    for abi in selected_abis(None if name == 'Universal' else name)}
            self.reports[name] = {'status': 'passed', 'source_sha256': 'source',
                                  'apk': {'apk': name + '.apk', 'apk_sha256': name,
                                          'native_libraries': libs, 'certificate_sha256': 'same'}}

    def test_correct(self):
        self.assertEqual(len(validate(self.reports, 'source')['apks']), 3)

    def test_different_signer(self):
        self.reports['arm64-v8a']['apk']['certificate_sha256'] = 'another'
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_stale(self):
        with self.assertRaises(ValueError):
            validate(self.reports, 'other')

    def test_swapped_library(self):
        self.reports['Universal']['apk']['native_libraries']['arm64-v8a']['libApplicationMain.so']['sha256'] = 'old'
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_extra_abi(self):
        self.reports['arm64-v8a']['apk']['native_libraries']['x86'] = {}
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_missing_package(self):
        del self.reports['Universal']
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_reused_path(self):
        self.reports['arm64-v8a']['apk']['apk'] = './Universal.apk'
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_reused_digest(self):
        self.reports['arm64-v8a']['apk']['apk_sha256'] = 'Universal'
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_empty_native_libraries(self):
        for name in ('Universal', 'arm64-v8a'):
            self.reports[name]['apk']['native_libraries']['arm64-v8a'] = {}
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_empty_digest(self):
        self.reports['arm64-v8a']['apk']['apk_sha256'] = ''
        with self.assertRaises(ValueError):
            validate(self.reports, 'source')

    def test_unknown_abi(self):
        with self.assertRaises(ValueError):
            selected_abis('other')


if __name__ == '__main__':
    unittest.main()
