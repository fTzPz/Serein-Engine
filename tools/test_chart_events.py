"""Content-audit regressions, runnable without Haxe or game binaries."""
import json
from pathlib import Path
import unittest

if __package__:
    from .audit_serein_content import active_haxe_source, event_commands
else:
    from audit_serein_content import active_haxe_source, event_commands


class EventAuditTests(unittest.TestCase):
    def test_multiple_blocks_keep_order_and_duplicates(self):
        first = ['A', 0, False]
        second = ['B', {'target': 1}, '']
        row = [-2.5, [first], [second, first], {'mod': 1}, ['opaque']]
        original = json.dumps(row)
        self.assertEqual(event_commands(row), [first, second, first])
        self.assertEqual(json.dumps(row), original)

    def test_invalid_groups(self):
        for row in (None, [], [True, [['A']]], [float('inf'), [['A']]],
                    [0, []], [0, None], [0, [['A']], [['B'], [12]]]):
            with self.subTest(row=row), self.assertRaises(ValueError):
                event_commands(row)

    def test_bundled_psych_rows(self):
        root = Path(__file__).resolve().parents[1] / 'assets/shared/data'
        files = sorted(root.glob('*/events.json'))
        self.assertTrue(files, 'No Psych event fixtures found')
        for path in files:
            data = json.loads(path.read_bytes())
            if isinstance(data.get('song'), dict):
                data = data['song']
            for index, row in enumerate(data['events']):
                with self.subTest(song=path.parent.name, row=index):
                    commands = event_commands(row)
                    self.assertEqual(event_commands([row[0], commands]), commands)
                    self.assertEqual(commands[:len(row[1])], row[1])

    def test_conditional_source_keeps_inline_operators(self):
        source = 'if (paused #if android || button #end) stop();'
        self.assertIn('|| button', active_haxe_source(source, {'android'}))
        self.assertNotIn('button', active_haxe_source(source, {'windows'}))
        guard = '#if (windows && !android) one #elseif (android || ios) two #else three #end'
        for define, expected in [('windows', 'one'), ('android', 'two'), ('ios', 'two'), ('web', 'three')]:
            self.assertEqual(active_haxe_source(guard, {define}).strip(), expected)


if __name__ == '__main__':
    unittest.main()
