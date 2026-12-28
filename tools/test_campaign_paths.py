"""Filename resolution checks. No engine build or media reads."""
import unittest
from audit_campaigns import key, resolve


class CampaignPaths(unittest.TestCase):
    def test_mix_names(self):
        self.assertEqual(key("Blazin'"), 'blazin')
        self.assertEqual(key('Dad Battle (Pico Mix)'), 'dad-battle-(pico-mix)')
        self.assertEqual(key('Lit Up (BF Mix)'), 'lit-up-(bf-mix)')

    def test_explicit_normal(self):
        paths = {'assets/shared/data/test/test-normal.json'}
        self.assertEqual(resolve(paths, 'test', 'normal'), 'test')
        self.assertIsNone(resolve(paths, 'test', 'easy'))

    def test_remix_difficulty_is_exact(self):
        paths = {'assets/shared/data/test-erect/test-erect-nightmare.json'}
        self.assertEqual(resolve(paths, 'test', 'nightmare'), 'test-erect')
        self.assertIsNone(resolve(paths, 'test', 'erect'))
        paths.add('assets/shared/data/test/test-nightmare.json')
        self.assertEqual(resolve(paths, 'test', 'nightmare'), 'test')


if __name__ == '__main__':
    unittest.main()
