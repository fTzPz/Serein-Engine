import haxe.Json;
import serein.converter.ChartConverter;
import serein.timing.NoteRenderDistance;

class ConverterTests {
    static var checks=0;
    static function ok(value:Bool,message:String):Void {checks++;if(!value)throw message;}
    static function rejects(run:Void->Void,message:String):Void {
        var failed=false;try run() catch(e:Dynamic)failed=true;ok(failed,message);
    }
    static function near(a:Float,b:Float):Bool return Math.abs(a-b)<0.00001;
    static function notes(song:Dynamic):Array<Dynamic> {
        var all:Array<Dynamic>=[];for(s in (cast song.notes:Array<Dynamic>))for(n in (cast s.sectionNotes:Array<Dynamic>))all.push(n);return all;
    }
    static function psych():Dynamic return {song:'fixture',bpm:120,speed:1,notes:[
        {mustHitSection:false,lengthInSteps:16,sectionNotes:[[0,0,0],[500,4,800],[1000,8,0]]},
        {mustHitSection:true,lengthInSteps:16,sectionNotes:[[2000,0,0],[2500,4,0]]}]};
    static function vslice():Dynamic return {version:'2.0.0',scrollSpeed:{normal:1,hard:2},
        notes:{normal:[{t:3000,d:4,l:2000},{t:0,d:0},{t:1500,d:1,k:'custom-kind'}],hard:[{t:1500,d:5}]},
        events:([{t:750,e:'FocusCamera',v:{char:1}},{t:1000,e:'custom-event',v:{a:1,b:2,c:3}}]:Array<Dynamic>)};
    static function meta():Dynamic return {songName:'BPM fixture',timeFormat:'ms',timeChanges:[{t:1500,bpm:240},{t:0,bpm:120}],
        playData:{difficulties:['normal','hard'],stage:'mainStage',characters:{player:'bf',opponent:'dad',girlfriend:'gf'}}};
    static function main():Void {
        var geometry=serein.converter.VSlicePlacement.calculate(989.5,885,300,400,17,14,-18,36,-100,-100);
        ok(near(geometry.x,856.5) && near(geometry.y,499) && near(geometry.cameraX,888.5) && near(geometry.cameraY,635),'Foot anchor and camera offsets use actual idle dimensions');
        ok(serein.converter.VSlicePlacement.calculate(0,0,0,400,0,0,0,0,0,0)==null,'Reject missing idle bounds');
        var original=psych(),before=Json.stringify(original),r=ChartConverter.convert({song:original});
        var n=notes(r.charts.get('normal'));
        ok(n[0][1]==4 && n[1][1]==0,'Legacy mustHitSection=false side mapping');
        ok(n[2][1]==8,'Independent GF lane retained');
        ok(n[3][1]==0 && n[4][1]==4,'Legacy mustHitSection=true side mapping');
        ok(n[1][2]==800,'Sustain unchanged');
        ok(Json.stringify(original)==before,'Psych input mutation');
        rejects(() -> ChartConverter.exportChart(r.charts.get('normal'),true),'Legacy export must reject independent GF lanes');
        var absolute=psych();absolute.format='psych_v1';
        ok(notes(ChartConverter.convert(absolute).charts.get('normal'))[0][1]==0,'Absolute Psych notes must not flip');
        var gf=psych();gf.notes[0].gfSection=true;
        ok(notes(ChartConverter.convert(gf).charts.get('normal'))[0][1]==8,'GF section note role');
        var safe=psych();safe.notes[0].sectionNotes.pop();
        var song=ChartConverter.convert(safe).charts.get('normal');
        var exported=ChartConverter.exportChart(song,true);
        ok(Json.stringify(notes(ChartConverter.convert(exported).charts.get('normal')))==Json.stringify(notes(song)),'Legacy export round trip');
        var raw=vslice(),metadata=meta(),rawBefore=Json.stringify(raw),metaBefore=Json.stringify(metadata);
        var converted=ChartConverter.convert(raw,metadata),normal=converted.charts.get('normal');
        ok(converted.noteCount==4,'All difficulties converted');
        ok(notes(normal).length==3 && notes(converted.charts.get('hard')).length==1,'Difficulty note isolation');
        ok(notes(normal)[0][0]==0 && notes(normal)[2][0]==3000,'Stable note order');
        ok(notes(normal)[2][2]==2000,'Long sustain retained past last head');
        ok(notes(normal)[1][3]=='custom-kind','Custom note type retained');
        ok(normal.notes[0].mustHitSection==true && normal.notes[1].mustHitSection==false,'FocusCamera applied at its timestamp');
        ok(near(normal.notes[0].sectionBeats,1.5),'Camera change splits section');
        var at:Float=0,bpm:Float=normal.bpm,found=false;
        for(s in (cast normal.notes:Array<Dynamic>)) {
            if(s.changeBPM==true)bpm=s.bpm;
            if(near(at,1500)) {found=true;ok(bpm==240,'Mid-measure BPM must apply at 1500ms');
                ok(s.sectionNotes[0][0]==1500,'Boundary note goes into new section');}
            at+=s.sectionBeats*60000/bpm;
        }
        ok(found,'BPM boundary exists');ok(at>5000,'Section timeline covers sustain end');
        ok(converted.unsupported.length==1 && converted.unsupported[0].v.c==3,'Unknown event payload kept in full');
        ok(normal.events.length==1 && normal.events[0][1][0][0]=='V-Slice Camera Focus','Classic focus retained explicitly; unknown event not activated');
        var eventChart=vslice();
        eventChart.events=([
            {t:100,e:'FocusCamera',v:{char:2,x:0,y:0,ease:'CLASSIC'}},
            {t:200,e:'FocusCamera',v:{char:1,ease:'linear',duration:8}},
            {t:300,e:'FocusCamera',v:{char:0,x:15}},
            {t:400,e:'PlayAnimation',v:{target:'gf',anim:'cheer',force:true}},
            {t:400,e:'PlayAnimation',v:{target:'bf',anim:'hey'}},
            {t:500,e:'PlayAnimation',v:{target:'stage-prop',anim:'idle',force:true}}
        ]:Array<Dynamic>);
        var mapped=ChartConverter.convert(eventChart,metadata);
        var mappedEvents:Array<Dynamic>=mapped.charts.get('normal').events;
        ok(mapped.unsupported.length==0 && mappedEvents.length==6,'Map camera, actor and prop events');
        ok(mappedEvents[5][1][0][0]=='V-Slice Prop Animation' && mappedEvents[5][1][0][1]=='stage-prop','Named prop is independent of actor aliases');
        ok(mappedEvents[0][1][0][1]=='girlfriend','GF classic focus retained');
        ok(mappedEvents[3][1][0][2]=='GF,true' && mappedEvents[4][1][0][2]=='BF,false','Animation force and same-time order retained');
        var focus=serein.converter.VSliceEventPayload.parse(mappedEvents[1][1][0][1],'focus');
        ok(focus.duration==8 && focus.ease=='linear','Camera timing and ease preserved');
        ok(serein.converter.VSliceEventPayload.parse(mappedEvents[2][1][0][1],'focus').x==15,'Camera offset preserved');
        ok(serein.converter.VSliceEventPayload.parse('{"char":9}','focus')==null,'Invalid focus target rejected');
        ok(serein.converter.VSliceEvents.classicFocus({char:0,duration:-1})==null,'Classic focus rejects invalid duration');
        ok(serein.converter.VSliceEvents.classicFocus({char:1,unknown:true})==null,'Unknown focus field cannot change section focus');
        var unknownFocus:Dynamic={t:12,e:'FocusCamera',v:{char:1,unknown:true}};
        var invalidFocus:Dynamic={t:13,e:'FocusCamera',v:{char:0,duration:-1}};
        var focusAudit=serein.converter.VSliceEvents.convert([unknownFocus,invalidFocus],1);
        ok(focusAudit.events.length==0 && focusAudit.unsupported.length==2,'Unsupported focus payloads are not silently converted');
        ok(Json.stringify(focusAudit.unsupported[0])==Json.stringify(unknownFocus),'Unsupported focus preserved intact');
        var textFocus:Dynamic={t:750,e:'FocusCamera',v:{char:'1',x:'0',y:'0'}};
        var textChartSource=vslice();
        textChartSource.events=[textFocus];
        var textChart=ChartConverter.convert(textChartSource,metadata).charts.get('normal');
        ok(textChart.events[0][1][0][0]=='V-Slice Camera Focus' && textChart.events[0][1][0][1]=='opponent',
            'Text numeric camera fields import as authored opponent focus');
        ok(textChart.notes[1].mustHitSection==false,'Text numeric camera focus also splits the chart section');
        var timedText=serein.converter.VSliceEventPayload.focus({char:'-1',x:'-15.25',y:'2e2',duration:'2.5',ease:'linear'});
        ok(timedText!=null && timedText.char==-1 && timedText.x==-15.25 && timedText.y==200 && timedText.duration==2.5,
            'Text numeric camera offsets and timing keep their precision');
        for(value in ['','12px','0x10','NaN','Infinity','1e999'])
            ok(serein.converter.VSliceEventPayload.focus({x:value})==null,'Invalid text camera number: '+value);

        ok(serein.converter.VSliceEventPayload.parse('{"zoom":1.2,"mode":"stage","ease":"quad","easeDir":"Out"}','zoom').ease=='quadOut','Zoom mode and ease direction');
        ok(serein.converter.VSliceEventPayload.parse('{"scroll":2,"strumline":"player"}','scroll').strumline=='player','Per-side scroll not silently applied to both');
        var velocity = serein.converter.VSliceEvents.convert([
            {t: 100, e: 'ScrollVelocity', v: {velocity: 0, duration: 0, strumline: 'opponent'}},
            {t: 200, e: 'ScrollVelocity', v: {velocity: -1, useStart: true, startVelocity: 0.5, ease: 'sine', easeDir: 'Out'}}
        ], 1);
        ok(velocity.unsupported.length == 0 && velocity.events.length == 2, 'Import stopped and reverse note motion');
        var freeze = serein.converter.VSliceEventPayload.parse(velocity.events[0][1][0][1], 'velocity');
        var reverse = serein.converter.VSliceEventPayload.parse(velocity.events[1][1][0][1], 'velocity');
        ok(freeze.velocity == 0 && freeze.strumline == 'opponent', 'Retain the target side of the stop');
        ok(reverse.velocity == -1 && reverse.startVelocity == 0.5 && reverse.ease == 'sineOut', 'Retain start velocity and easing');
        ok(serein.converter.VSliceEventPayload.velocity({velocity: 0, duration: -1}) == null
           && serein.converter.VSliceEventPayload.velocity({velocity: 1, strumline: 'unknown'}) == null,
           'Reject invalid motion without reassigning it to a valid lane');
        var motion = new serein.converter.ScrollVelocityTimeline([
            {time: 100, velocity: 0, duration: 0, startVelocity: null, ease: 'linear'},
            {time: 300, velocity: 1, duration: 100, startVelocity: null, ease: 'linear'}
        ], (_, time) -> time);
        ok(motion.visualTime(50) == 50 && motion.visualTime(200) == 100, 'Only the note display freezes');
        ok(Math.abs(motion.visualTime(350) - 237.5) < 0.001 && motion.visualTime(400) == 400 && motion.visualTime(500) == 500,
            'Return to the original clock at the end of recovery');
        ok(motion.visualTime(200) == 100, 'Seeking does not depend on the previously rendered frame');
        var backward = new serein.converter.ScrollVelocityTimeline([
            {time: 100, velocity: -1, duration: 0, startVelocity: null, ease: 'linear'}
        ], (_, time) -> time);
        ok(backward.visualTime(150) == 50, 'Negative velocity reverses display motion with unchanged note spacing');
        ok(serein.converter.VSliceEventPayload.fraction(250,0,500)==0.5,'Song-clock interpolation');
        ok(serein.converter.VSliceEventPayload.parse('{"rate":0,"intensity":1}','bop').rate==0,'Camera bop disabled safely');
        var roses=serein.converter.VSliceEventPayload.parse('{"rate":2,"offset":1,"intensity":1.1}','bop');
        ok(roses.offset==1 && serein.converter.VSliceEventPayload.bopDue(4,roses.rate,roses.offset) && !serein.converter.VSliceEventPayload.bopDue(0,roses.rate,roses.offset),'Roses Erect original offset retained');
        ok(serein.converter.VSliceEventPayload.bopDue(2,0.5,0) && !serein.converter.VSliceEventPayload.bopDue(1,0.5,0),'Half-beat camera bop');
        ok(!serein.converter.VSliceEventPayload.bopDue(0,0,0),'Disabled bop avoids modulo zero');
        var stress=serein.converter.VSliceEventPayload.parse('{"char":1,"id":"tankman-bloody"}','healthIcon');
        ok(stress.id=='tankman-bloody'&&stress.char==1,'Stress Pico icon event retained');
        var spaghetti=serein.converter.VSliceEventPayload.parse('{"char":0,"id":"gf","flipX":true}','healthIcon');
        ok(spaghetti.flipX==true&&spaghetti.char==0,'Spaghetti player icon flip retained');
        ok(serein.converter.VSliceEventPayload.parse('{"id":"bf","scale":2}','healthIcon').scale==2,'Keep event icon size');
        ok(serein.converter.VSliceEventPayload.parse('{"rate":0,"target":"bf"}','dance')==null,'Reject unsupported zero dance rate');
        ok(Json.stringify(raw)==rawBefore && Json.stringify(metadata)==metaBefore,'V-Slice inputs must not mutate');
        ok(Json.stringify(ChartConverter.convert(raw,metadata).charts.get('normal'))==Json.stringify(normal),'Repeated conversion deterministic');
        var empty=vslice();empty.notes={normal:[]};
        ok(ChartConverter.convert(empty,metadata).noteCount==0,'Empty difficulty supported');
        rejects(() -> ChartConverter.convert(raw),'Missing V-Slice metadata');
        var bad=meta();bad.timeChanges[0].bpm=0;rejects(() -> ChartConverter.convert(raw,bad),'Zero BPM');
        bad=meta();bad.timeChanges.push({t:1500,bpm:100});rejects(() -> ChartConverter.convert(raw,bad),'Duplicate BPM timestamp');
        bad=meta();bad.timeChanges[1].t=5;rejects(() -> ChartConverter.convert(raw,bad),'Missing initial BPM');
        var badRaw=vslice();badRaw.notes.normal[0].d=8;rejects(() -> ChartConverter.convert(badRaw,metadata),'V-Slice unsupported lane');
        badRaw=vslice();badRaw.notes.normal[0].l=-1;rejects(() -> ChartConverter.convert(badRaw,metadata),'Negative sustain');
        rejects(() -> ChartConverter.parse('{broken'),'Invalid JSON');
        rejects(() -> ChartConverter.convert({song:'no chart'}),'Unknown input');
        var maskEvents:Array<Dynamic> = [
            {t: 61982, e: 'EnableMask', v: {}},
            {t: 62000, e: 'EnableMask', v: {unsupported: true}}
        ];
        var mask = serein.converter.VSliceEvents.convert(maskEvents, 1);
        ok(Json.stringify(mask.events) == '[[61982,[["EnableMask","",""]]]]', 'Preserve the exact mask event time for the stage handler');
        ok(mask.unsupported.length == 1 && mask.unsupported[0].v.unsupported, 'Keep unknown mask payloads in the review report');
        var cue = {t: 62741.5, e: 'CustomEvent', v: {name: 'StageCue', duration: 2, params: [{name: 'mode', value: 'blue'}]}};
        var scripted = serein.converter.VSliceEvents.convert([cue], 1);
        var cueRow:Array<Dynamic> = scripted.events[0];
        var emitted:Array<Dynamic> = (cast cueRow[1]:Array<Dynamic>)[0];
        ok(cueRow[0] == cue.t && emitted[0] == 'V-Slice Custom Event' && emitted[1] == cue.v.name,
            'Schedule the exact custom event timing and retain its script name');
        ok(emitted[2] == Json.stringify(cue.v) && scripted.unsupported.length == 1,
            'Preserve custom parameters and keep the event in the handler review report');
        var cuePayload=Json.parse(emitted[2]);
        ok(serein.converter.VSliceEventPayload.customName(cuePayload) == 'StageCue', 'Runtime accepts the same custom event as the importer');
        ok(serein.converter.VSliceEventPayload.customName({name:'  '}) == null, 'Blank custom event names are not dispatched');
        var shader=serein.converter.VSliceEventPayload.spriteShader('{"shader":"ui/tint","uniforms":{"amount":0.6}}');
        ok(shader != null && shader.shader == 'ui/tint' && shader.uniforms.get('amount') == 0.6,
            'Allow imported shader subdirectories and preserve float values');
        ok(serein.converter.VSliceEventPayload.spriteShader('{"shader":"../tint"}') == null, 'Reject shader paths outside the shader folders');
        ok(serein.converter.VSliceEventPayload.spriteShader('{"shader":"sceneLighting","uniforms":{"shade":"1"}}') == null,
            'Reject type mismatches before assigning a shader');
        var displayChart=vslice();
        displayChart.events=([
            {t:200,e:'RenderDistance',v:{distance:700,strumline:'both'}},
            {t:200,e:'RenderDistance',v:{distance:3000,strumline:'opponent'}},
            {t:400,e:'RenderDistance',v:{useDefault:true,strumline:'player'}},
            {t:600,e:'RenderDistance',v:{distance:'invalid',strumline:'player'}},
        ]:Array<Dynamic>);
        var displayResult=ChartConverter.convert(displayChart,metadata);
        var displayEvents:Array<Dynamic>=displayResult.charts.get('normal').events;
        ok(displayResult.unsupported.length==1 && displayEvents.length==3,'Only valid preview render distances activate');
        ok(Json.stringify(displayEvents)==Json.stringify(displayResult.charts.get('hard').events),'Render distances use time, not chart scroll speed');
        var renderDistance=new NoteRenderDistance();
        ok(renderDistance.spawnHorizon(2000)==2000,'Charts without events retain their spawn horizon');
        for (i in 0...displayEvents.length) {
            var event=displayEvents[i][1][0];
            ok(event[0]=='Render Distance','V-Slice event dispatches to the built-in Serein event');
            renderDistance.apply(event[1],event[2]);
            if (i==0) {
                ok(renderDistance.hides(true,false,701) && !renderDistance.hides(true,false,700),'Player visibility uses the exact time boundary');
                ok(renderDistance.hides(false,false,701) && !renderDistance.hides(false,true,701),'Both strumlines change without touching GF');
            } else if (i==1) {
                ok(renderDistance.spawnHorizon(2000)==3000 && !renderDistance.hides(false,false,3000),'An extended opponent range can spawn earlier');
                ok(renderDistance.hides(true,false,701),'Same-time events apply in authored order and target one side');
            }
        }
        ok(!renderDistance.hides(true,false,9999) && renderDistance.hides(false,false,3001),'Reset restores only the selected strumline');
        renderDistance.apply('0','both');
        ok(renderDistance.hides(true,false,1) && !renderDistance.hides(false,false,0) && !renderDistance.hides(true,false,-1),'Zero range draws notes once they reach the receptors');
        renderDistance.apply('invalid','both');
        ok(renderDistance.hides(false,false,1),'Malformed legacy event values keep the previous range');
        var cn:Dynamic={meta:{bpm:100,name:'cn'},scrollSpeed:1,noteTypes:['custom'],strumLines:[
            {type:0,characters:['dad'],notes:[{time:0,id:2,sLen:0,type:0}]},
            {type:1,characters:['bf'],notes:[{time:100,id:1,sLen:400,type:1}]},
            {type:2,characters:['gf'],notes:[{time:200,id:3,sLen:0,type:0}]}],
            events:[{time:600,name:'BPM Change',params:[150]},{time:10,name:'Unknown',params:[1,2,3]}]};
        var cnResult=ChartConverter.convert(cn),cnNotes=notes(cnResult.charts.get('normal'));
        ok(cnNotes[0][1]==6 && cnNotes[1][1]==1 && cnNotes[2][1]==11,'Codename role mapping');
        ok(cnNotes[1][3]=='custom','Codename note type index mapping');
        ok(cnResult.unsupported[0].params.length==3,'Codename complete event params');
        cn.strumLines.push({type:1,notes:[]});rejects(() -> ChartConverter.convert(cn),'Refuse merging multiple player lines');
        ok(ChartConverter.slug('../A/B..')=='a-b','Output filename normalization');
        var template=sys.io.File.getContent('source/mobile/android/template/app/src/main/AndroidManifest.xml');
        var rendered=new haxe.Template(template).execute({ANDROID_PERMISSIONS:['android.permission.READ_EXTERNAL_STORAGE',
            'android.permission.WRITE_EXTERNAL_STORAGE','android.permission.MANAGE_EXTERNAL_STORAGE','android.permission.INTERNET'],
            APP_PACKAGE:'fixture.test',APP_BUILD_NUMBER:1,APP_VERSION:'1.0',ANDROID_INSTALL_LOCATION:'auto',HAS_ICON:true,
            APP_TITLE:'Fixture',WIN_FULLSCREEN:true,ANDROID_TARGET_SDK_VERSION:36,WIN_ORIENTATION:'landscape'});
        for(permission in ['READ_EXTERNAL_STORAGE','WRITE_EXTERNAL_STORAGE','MANAGE_EXTERNAL_STORAGE','INTERNET'])
            ok(rendered.split('android.permission.'+permission+'"').length-1==1,'Manifest permission must occur once: '+permission);
        ok(rendered.indexOf('android:maxSdkVersion="32"')>=0,'Read storage SDK cap retained');
        ok(rendered.indexOf('android:maxSdkVersion="29"')>=0,'Write storage SDK cap retained');
        ok(rendered.indexOf('ChartFileActivity')>=0,'Android file activity registered');
        ok(rendered.indexOf('@mipmap/ic_launcher')>=0&&rendered.indexOf('@drawable/icon')<0,'Manifest uses the launcher icon generated by pinned Lime');
        checks+=ModConverterTests.run();
        Sys.println('PASS: '+checks+' chart/mod conversion and Android manifest checks');
    }
}
