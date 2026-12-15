package states.editors;

import backend.EditorFilePicker;
import backend.engine.TimingProfileLab;
import backend.engine.TimingProfileLab.TimingProfile;
import states.editors.content.Prompt;

/** Serein's own isolated profile workbench. No changes are applied to songs. */
class EngineLabState extends MusicBeatState
{
    @:keep public var directMenuTouch:Bool = true;
    var picker:EditorFilePicker;
    var profileName:PsychUIInputText;
    var early:Array<PsychUINumericStepper> = [];
    var late:Array<PsychUINumericStepper> = [];
    var sample:PsychUINumericStepper;
    var readout:FlxText;
    var summary:FlxText;
    var notice:FlxText;
    var saved:String;
    var previous:String = '';

    override function create():Void
    {
        super.create();
        FlxG.camera.bgColor = 0xFF0A1728;
        FlxG.mouse.visible = true;
        picker = new EditorFilePicker();
        add(picker);
        title(36,55,FlxG.width-72,'SEREIN / ENGINE LAB',30);
        title(36,96,FlxG.width-72,'TIMING PROFILE   /   isolated experiment',18);
        panel(36,136,575,408,0xFF142A41);
        panel(628,136,616,408,0xFF102338);
        title(54,151,540,'01   Profile geometry',22);
        profileName = new PsychUIInputText(54,195,530,'Custom timing',18);
        add(profileName);
        title(54,242,160,'Judgement',16);
        title(234,242,140,'Early (ms)',16);
        title(420,242,140,'Late (ms)',16);
        var reference = TimingProfileLab.baseline();
        for(i in 0...4)
        {
            var y = 282 + i*55;
            title(54,y,160,TimingProfileLab.LABELS[i],19);
            var left = new PsychUINumericStepper(234,y,1,reference.early[i],1,500,0,108);
            var right = new PsychUINumericStepper(420,y,1,reference.late[i],1,500,0,108);
            early.push(left);late.push(right);add(left);add(right);
        }
        title(648,151,580,'02   Compare the same input',22);
        title(648,195,580,'Signed hit offset (negative = early)',16);
        sample = new PsychUINumericStepper(648,224,1,-35,-500,500,0,130);
        add(sample);
        readout = title(648,267,580,'',20);
        summary = title(648,338,580,'',19);
        notice = title(36,557,FlxG.width-72,'',15);
        button(36,610,'Open draft',() -> afterDiscard(openDraft));
        button(224,610,'Export draft',saveDraft);
        button(412,610,'Reset windows',() -> afterDiscard(resetDraft));
        button(600,610,'Back',leave);
        title(36,670,FlxG.width-72,'Drafts are experiments only. Original songs and saved preferences are unchanged.',14);
        saved=fingerprint();
        refresh();
    }

    function panel(x:Int,y:Int,w:Int,h:Int,color:Int):Void
    {
        var sprite=new FlxSprite(x,y).makeGraphic(1,1,color);
        sprite.setGraphicSize(w,h);sprite.updateHitbox();sprite.scrollFactor.set();add(sprite);
    }

    function title(x:Int,y:Int,w:Int,text:String,size:Int):FlxText
    {
        var field=EditorTheme.label(x,y,w,text,size,0xFFE0EEFC);add(field);return field;
    }

    function button(x:Int,y:Int,label:String,action:Void->Void):Void
        add(new PsychUIButton(x,y,label,action,172,42));

    function profile():TimingProfile
        return {schema:1,name:profileName.text,early:[for(step in early) step.value],late:[for(step in late) step.value]};

    function fingerprint():String return haxe.Json.stringify(profile());

    function loadProfile(p:TimingProfile):Void
    {
        profileName.text=p.name;
        for(i in 0...4) {early[i].value=p.early[i];late[i].value=p.late[i];}
        previous='';
        refresh();
    }

    function refresh():Void
    {
        var key=fingerprint()+':'+sample.value;
        if(key==previous) return;
        previous=key;
        try {
            var p=profile();
            var counts=TimingProfileLab.compare(p);
            var a=TimingProfileLab.judge(TimingProfileLab.baseline(),sample.value);
            var b=TimingProfileLab.judge(p,sample.value);
            readout.text='Reference: '+TimingProfileLab.LABELS[a]+'   |   Draft: '+TimingProfileLab.LABELS[b];
            var rows=['401 offsets, -200 to +200 ms','Judgement      Reference / Draft'];
            for(i in 0...5) rows.push(TimingProfileLab.LABELS[i]+':    '+counts[0][i]+' / '+counts[1][i]);
            summary.text=rows.join('\n');
            notice.text='Valid draft. Comparison is a deterministic test, not gameplay scoring.';
        } catch(e:Dynamic) {
            readout.text='Invalid timing profile';
            summary.text='';
            notice.text=Std.string(e);
        }
    }

    function afterDiscard(action:Void->Void):Void
    {
        if(picker.busy) return;
        PsychUIInputText.focusOn=null;
        if(fingerprint()==saved) action();
        else openSubState(new Prompt('Discard unsaved timing draft?',action,null,'Discard'));
    }

    function resetDraft():Void
    {
        var p=TimingProfileLab.baseline();p.name='Custom timing';
        loadProfile(p);
    }

    function openDraft():Void
    {
        picker.openJson(file -> {
            try {
                loadProfile(TimingProfileLab.read(file.bytes.toString()));
                saved=fingerprint();
                notice.text='Opened '+file.name;
            } catch(e:Dynamic) notice.text=Std.string(e);
        },null,e -> notice.text=Std.string(e));
    }

    function saveDraft():Void
    {
        if(picker.busy) return;
        PsychUIInputText.focusOn=null;
        try {
            var p=profile();var snapshot=fingerprint();
            picker.saveJson(TimingProfileLab.write(p),'timing-profile.draft.json',_ -> {
                saved=snapshot;notice.text='Draft exported. No gameplay settings changed.';
            },null,e -> notice.text=Std.string(e));
        } catch(e:Dynamic) notice.text=Std.string(e);
    }

    function leave():Void afterDiscard(() -> MusicBeatState.switchState(new MasterEditorMenu()));

    override function update(elapsed:Float):Void
    {
        super.update(elapsed);
        if(subState!=null || picker.busy) return;
        refresh();
        if(PsychUIInputText.focusOn==null && controls.BACK) leave();
    }

    override function destroy():Void
    {
        FlxG.mouse.visible=false;
        super.destroy();
    }
}
