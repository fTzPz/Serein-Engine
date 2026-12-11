#!/usr/bin/env python3
"""Verify actual packaged charts, vocal stems, weeks and conversion boundaries."""
import importlib.util
import hashlib
import json
import math
import re
from pathlib import Path
import unittest
from audit_serein_content import Audit, song_path

ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location('convert_erect',ROOT/'tools/convert_erect.py')
convert=importlib.util.module_from_spec(spec);spec.loader.exec_module(convert)

class ConversionTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.audit = Audit(ROOT, 'android')
        cls.audit.project_assets()

    def asset(self, key, folder=None):
        resolved = self.audit.resolve(key, folder=folder)
        self.assertIsNotNone(resolved, f'Missing packaged asset: {key}')
        return ROOT / resolved

    def test_story_and_freeplay_song_paths(self):
        self.assertEqual(sorted(p.name for p in (ROOT/'example_mods').iterdir() if p.suffix.lower() == '.zip'),['modTemplate.zip'])
        self.assertEqual((ROOT/'list.txt').read_text().strip(),'')
        for name in ['tutorial']+['week'+str(i) for i in range(1,8)]+['weekend1']:
            self.assertTrue(self.asset('weeks/'+name+'.json').is_file())
        for difficulty in ['erect','nightmare']:
            self.assertTrue(self.asset('images/menudifficulties/'+difficulty+'.png').is_file())

    def test_fractional_bpm_boundary_and_crossing_sustain(self):
        metadata={'timeChanges':[{'t':0,'bpm':120},{'t':1250,'bpm':240}]}
        chart={'events':[{'t':0,'e':'FocusCamera','v':{'char':0}}],
               'notes':{'erect':[{'t':1200.125,'d':0,'l':300.75},{'t':1250,'d':7,'k':'mom'},{'t':1750,'d':1}]}}
        sections=convert.sections_for(metadata,chart,'erect')
        self.assertEqual(sections[0]['sectionBeats'],2.5)
        self.assertTrue(sections[0]['mustHitSection'])
        self.assertEqual(sections[0]['sectionNotes'],[[1200.125,0,300.75,'']])
        self.assertEqual(sections[1]['bpm'],240)
        self.assertTrue(sections[1]['changeBPM'])
        self.assertEqual(sections[1]['sectionNotes'][0],[1250,7,0,'Alt Animation'])
        self.assertEqual(sum(len(s['sectionNotes']) for s in sections),3)

    def test_invalid_note_data_fails(self):
        metadata={'timeChanges':[{'t':0,'bpm':120}]}
        for note in [{'t':-1,'d':0},{'t':0,'d':8},{'t':0,'d':1.5},{'t':math.inf,'d':0},{'t':True,'d':0},{'t':0,'d':0,'l':-1}]:
            with self.subTest(note=note),self.assertRaises(ValueError):
                convert.sections_for(metadata,{'events':[],'notes':{'erect':[note]}},'erect')

    def test_original_provenance_hashes(self):
        manifest = ROOT/'vendor/p-slice/asset-provenance.json'
        if not manifest.exists():
            self.skipTest('Restored source has no original P-Slice provenance manifest; bundled content is checked separately.')
        provenance=json.loads(manifest.read_text())
        for item in provenance['files']:
            path=ROOT/item['source_path']
            self.assertEqual(hashlib.sha256(path.read_bytes()).hexdigest(),item['sha256'])

    def test_bundled_erect_charts_and_audio(self):
        # Resolve exactly the sources shipped by Project.xml, not a historical
        # duplicate assets/base_game tree which no longer contains all stems.
        charts=[ROOT/source for dest,source in self.audit.runtime.items()
                if dest.startswith('assets/shared/data/')
                and dest.endswith(('-erect-erect.json','-erect-nightmare.json'))]
        self.assertEqual(len(charts),34)
        self.assertEqual(len({path.parent.name for path in charts}),17)
        for path in charts:
            raw=json.loads(path.read_text())
            chart=raw['song'] if isinstance(raw.get('song'),dict) else raw
            self.assertGreater(sum(len(section['sectionNotes']) for section in chart['notes']),0)
            self.assertTrue(math.isfinite(chart['bpm']) and chart['bpm']>0)
            self.assertTrue(math.isfinite(chart['speed']) and chart['speed']>0)
            for character in ['player1','player2','gfVersion']:
                name=chart.get(character)
                if name:
                    self.assertTrue(self.asset('characters/'+name+'.json').is_file())
            slug = song_path(chart['song'])
            for name in ['Inst.ogg','Voices-Player.ogg','Voices-Opponent.ogg']:
                self.assertEqual(self.asset(slug+'/'+name, folder='songs').read_bytes()[:4],b'OggS')

    def test_all_standard_weeks_and_weekend_audio(self):
        root=ROOT/'assets/shared/weeks'
        names=['tutorial']+['week'+str(i) for i in range(1,8)]+['weekend1']
        song_count=0
        for name in names:
            week=json.loads((root/(name+'.json')).read_text())
            for song,_,_ in week['songs']:
                song_count+=1
                path=re.sub(r'''[.,'"%?!]''','',re.sub(r'[~&;:<>#\s]','-',song)).strip().lower()
                self.assertTrue(self.asset('data/'+path+'/'+path+'.json').is_file())
                self.assertEqual(self.asset(path+'/Inst.ogg', folder='songs').read_bytes()[:4],b'OggS')
        self.assertEqual(song_count,26)

if __name__=='__main__':unittest.main(verbosity=2)
