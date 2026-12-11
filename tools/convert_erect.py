#!/usr/bin/env python3
"""Convert pinned Moon/V-Slice Erect resources to a normal Psych 1.0 mod pack."""
import bisect
import copy
import json
import math
from pathlib import Path
import shutil
import sys

ROOT = Path(__file__).resolve().parents[1]
ALIASES = {'dadbattle':'dad-battle'}
VOCAL_ALIASES = {'pico-playable':'pico','bf-dark':'bf','spooky-dark':'spooky','senpai-angry':'senpai'}
STAGES = {'bopeebo':'stage','fresh':'stage','dadbattle':'stage','spookeez':'spooky','south':'spooky',
          'pico':'philly','philly-nice':'philly','blammed':'philly','satin-panties':'limo','high':'limo',
          'cocoa':'mall','eggnog':'mall','senpai':'school','roses':'school','thorns':'schoolEvil',
          'ugh':'tank','darnell':'phillyStreets'}
GROUPS = [
    ('erect-week1', 'Daddy Dearest Erect', ['bopeebo', 'fresh', 'dadbattle']),
    ('erect-week2', 'Spooky Erect', ['spookeez', 'south']),
    ('erect-week3', 'Pico Erect', ['pico', 'philly-nice', 'blammed']),
    ('erect-week4', 'Mom Erect', ['satin-panties', 'high']),
    ('erect-week5', 'Christmas Erect', ['cocoa', 'eggnog']),
    ('erect-week6', 'School Erect', ['senpai', 'roses', 'thorns']),
    ('erect-week7', 'Tankman Erect', ['ugh']),
    ('erect-weekend1', 'Weekend Erect', ['darnell']),
]

def number(value, name, minimum=0):
    if isinstance(value, bool) or not isinstance(value, (int,float)) or not math.isfinite(value) or value < minimum:
        raise ValueError('Invalid '+name+': '+repr(value))
    return float(value)

def sections_for(metadata, chart, difficulty):
    changes = sorted(metadata['timeChanges'], key=lambda c:c['t'])
    if not changes or changes[0]['t'] != 0: raise ValueError('Initial BPM must start at zero')
    for c in changes:
        number(c['t'], 'BPM time'); number(c['bpm'], 'BPM', 0.001)
    note_data = sorted(chart['notes'][difficulty], key=lambda n:n['t'])
    end = max([0]+[number(n['t'],'note time')+number(n.get('l',0),'sustain') for n in note_data]+[number(e['t'],'event time') for e in chart['events']])+1000
    focus = sorted([e for e in chart['events'] if e['e']=='FocusCamera'],key=lambda e:e['t'])
    result=[]; boundaries=[]; time=0.0; change_index=0; focus_index=0; camera=1
    while time <= end:
        while change_index+1 < len(changes) and changes[change_index+1]['t'] <= time+1e-7:change_index+=1
        bpm=changes[change_index]['bpm']
        next_change=changes[change_index+1]['t'] if change_index+1<len(changes) else math.inf
        section_end=min(time+240000/bpm,next_change)
        if section_end-time<1e-7: raise ValueError('Invalid BPM boundary')
        while focus_index<len(focus) and focus[focus_index]['t']<=time+1e-7:
            camera=int(focus[focus_index]['v'].get('char',1));focus_index+=1
        boundaries.append(time)
        result.append({'sectionNotes':[], 'sectionBeats':(section_end-time)*bpm/60000, 'mustHitSection':camera==0,
                       'gfSection':camera==2,'altAnim':False,'changeBPM':len(result)==0 or abs(time-changes[change_index]['t'])<1e-7,
                       'bpm':bpm})
        time=section_end
    for note in note_data:
        t=number(note['t'],'note time');lane=number(note['d'],'note lane')
        if lane != int(lane) or lane>7:raise ValueError('Unsupported note lane')
        kind=note.get('k','')
        kind={'':'','mom':'Alt Animation','noanim':'No Animation','ugh':'Alt Animation','censor':''}.get(kind)
        if kind is None:raise ValueError('Unsupported note kind: '+repr(note.get('k')))
        section=max(0,bisect.bisect_right(boundaries,t+1e-8)-1)
        result[section]['sectionNotes'].append([t,int(lane),number(note.get('l',0),'sustain'),kind])
    return result

def converted_events(chart):
    result=[]
    for e in chart['events']:
        t=number(e['t'],'event time');kind=e['e'];v=e.get('v',{})
        if kind=='FocusCamera':
            args=['Moon Focus Camera',str(v.get('char',1)),str(v.get('x',0))+','+str(v.get('y',0))]
        elif kind=='ZoomCamera':
            args=['Moon Zoom Camera',str(v.get('zoom',1)),','.join(str(v.get(k,d)) for k,d in [('duration',0),('ease','linear'),('mode','absolute')])]
        elif kind=='SetCameraBop':
            args=['Moon Camera Bop',str(v.get('intensity',1)),str(v.get('rate',4))]
        elif kind=='PlayAnimation':
            args=['Play Animation',v.get('anim','idle'),v.get('target','boyfriend')]
        else:raise ValueError('Unsupported event: '+kind)
        result.append([t,[args]])
    return result

def convert(original:Path):
    source=original/'gameplay/songs'
    output=ROOT/'example_mods/erect'
    output.mkdir(parents=True,exist_ok=True)
    summaries={}
    for chart_path in sorted(source.glob('*/*-chart-erect.json')):
        song=chart_path.parent.name
        metadata=json.loads((chart_path.parent/(song+'-metadata-erect.json')).read_text())
        chart=json.loads(chart_path.read_text())
        base_name=ALIASES.get(song,song)
        base_path=ROOT/'assets/base_game/shared/data'/base_name/(base_name+'.json')
        if not base_path.exists():raise ValueError('Base Psych chart missing: '+base_name)
        base=json.loads(base_path.read_text())
        if isinstance(base.get('song'),dict):base=base['song']
        display='Dad Battle Erect' if song=='dadbattle' else metadata['songName']
        target=base_name+'-erect'
        data_dir=output/'data'/target;data_dir.mkdir(parents=True,exist_ok=True)
        count={}
        for difficulty in ['erect','nightmare']:
            converted=copy.deepcopy(base)
            converted.update({'song':display,'format':'psych_v1','notes':sections_for(metadata,chart,difficulty),
                              'events':converted_events(chart),'bpm':metadata['timeChanges'][0]['bpm'],
                              'speed':number(chart['scrollSpeed'][difficulty],'scroll speed',0.001),
                              'needsVoices':True,'offset':metadata.get('offsets',{}).get('instrumental',0),
                              'stage':STAGES[song],'gfVersion':base.get('gfVersion',base.get('player3'))})
            (data_dir/(target+'-'+difficulty+'.json')).write_text(json.dumps({'song':converted},separators=(',',':')))
            count[difficulty]=sum(len(s['sectionNotes']) for s in converted['notes'])
        audio_dir=output/'songs'/target;audio_dir.mkdir(parents=True,exist_ok=True)
        shutil.copy2(chart_path.parent/'Inst-erect.ogg',audio_dir/'Inst.ogg')
        chars=metadata['playData']['characters']
        for direction,field in [('Player','playerVocals'),('Opponent','opponentVocals')]:
            voices=chars.get(field,[chars['player' if direction=='Player' else 'opponent']])
            if len(voices)!=1:raise ValueError('Multiple vocal stems need explicit mixing')
            voice_path=chart_path.parent/('Voices-'+voices[0]+'-erect.ogg')
            if not voice_path.exists():voice_path=chart_path.parent/('Voices-'+VOCAL_ALIASES.get(voices[0],voices[0])+'-erect.ogg')
            shutil.copy2(voice_path,audio_dir/('Voices-'+direction+'.ogg'))
        summaries[song]={'name':display,'path':target,'notes':count,'stage':converted['stage'],'player':converted['player1'],'opponent':converted['player2']}
    week_dir=output/'weeks';week_dir.mkdir(exist_ok=True)
    order=[]
    for filename,title,songs in GROUPS:
        if any(song not in summaries for song in songs):raise ValueError('Erect song missing from '+filename)
        week={'songs':[[summaries[song]['name'],icon_for(song),[120,90,210]] for song in songs],
              'weekCharacters':['dad','bf','gf'],'weekBackground':'stage','weekBefore':'',
              'storyName':title,'weekName':title,'startUnlocked':True,'hiddenUntilUnlocked':False,
              'hideStoryMode':False,'hideFreeplay':False,'difficulties':'Erect, Nightmare'}
        (week_dir/(filename+'.json')).write_text(json.dumps(week,indent=2))
        order.append(filename)
    (week_dir/'weekList.txt').write_text('\n'.join(order)+'\n')
    (output/'pack.json').write_text(json.dumps({'name':'Erect & Nightmare','description':str(len(summaries))+' original Erect songs, converted charts and split vocals. Uses Psych stages.','restart':False,'runsGlobally':False,'color':[120,90,210]},indent=2))
    (output/'conversion-report.json').write_text(json.dumps({'songs':list(summaries.values()),'song_count':len(summaries),'chart_count':len(summaries)*2,
       'visuals':'Original Psych stages and characters; Moon Erect stage scripts are not loaded.',
       'note_kinds':{'mom':'Alt Animation','ugh':'Alt Animation','noanim':'No Animation','censor':'Normal note'},
       'source_commit':'324e92e2336c84c0596bae581d73fb208c492f8e'},indent=2))
    return summaries

def icon_for(song):
    for _,_,group in GROUPS:
        if song in group:
            first=group[0]
            return {'bopeebo':'dad','spookeez':'spooky','pico':'pico','satin-panties':'mom','cocoa':'parents','senpai':'senpai-pixel','ugh':'tankman','darnell':'darnell'}[first]
    return 'face'

if __name__=='__main__':
    if len(sys.argv)!=2:raise SystemExit('Usage: python tools/convert_erect.py ORIGINAL_RESOURCE_DIRECTORY')
    result=convert(Path(sys.argv[1]).resolve())
    print('Converted',len(result),'songs,',len(result)*2,'charts')
