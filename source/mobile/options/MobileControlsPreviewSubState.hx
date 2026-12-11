package mobile.options;

import flixel.group.FlxGroup;
import mobile.objects.Hitbox;
import mobile.objects.HitboxStyle;
import mobile.backend.HitboxImagePicker;
import serein.ui.MobileControlsMenu as Menu;
import serein.ui.MobileLayout;
import serein.ui.MobileLayout.TouchRect;

/** Serein Touch Lab: native preview with an independent visual design. */
class MobileControlsPreviewSubState extends MusicBeatSubstate
{
    @:keep public var directMenuTouch:Bool = true;
    var preview:Hitbox;
    final settings = new FlxGroup();
    final testHud = new FlxGroup();
    var picker:HitboxImagePicker;
    var selected:Int = 0;
    var firstRow:Int = 0;
    var rgbLane:Int = 0;
    var keys:Array<String> = [];
    var bars:Array<FlxSprite> = [];
    var names:Array<FlxText> = [];
    var values:Array<FlxText> = [];
    var swatches:Array<FlxSprite> = [];
    var description:FlxText;
    var descriptionTitle:FlxText;
    var message:FlxText;
    var page:FlxText;
    var cursor = new FlxPoint();
    var heldButton:Int = -1;
    var heldPointer:Int = -1;
    var touchRepeat:Float = 0;
    var keyboardRepeat:Float = 0;
    var repeatDirection:Int = 0;
    var closing:Bool = false;

    override public function create():Void
    {
        super.create();
        var backdrop = new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF0B1426);
        backdrop.scrollFactor.set();
        add(backdrop);
        add(settings);
        HitboxStyle.reloadImage();
        card(Menu.settings(FlxG.width,FlxG.height));
        card(Menu.details(FlxG.width,FlxG.height));
        label(40,24,900,'MOBILE CONTROLS',34,0xFFF1F8FF);
        label(42,72,850,'SEREIN TOUCH LAB  /  Make the controls yours',16,0xFF7DBFD9);
        label(50,132,580,'INPUT & APPEARANCE',14,0xFF62E0DB);
        for (i in 0...Menu.VISIBLE_ROWS)
        {
            bars.push(solid(Menu.row(FlxG.width,FlxG.height,i),0xFFFFFFFF));
            names.push(label(60,178+i*48,350,'',19,0xFFDBEAF7));
            values.push(label(416,178+i*48,242,'',19,0xFF78DCD8,RIGHT));
        }
        descriptionTitle = label(736,142,480,'',24,0xFF78DCD8);
        description = label(736,196,480,'',18,0xFFE0ECF5);
        for (i in 0...4) swatches.push(solid(Menu.rect(FlxG.width,FlxG.height,740+i*120,402,100,24),0xFFFFFFFF));
        message = label(736,454,480,'',15,0xFFB2D8EE);
        page = label(512,512,145,'',11,0xFF94B2D0,RIGHT);
        var commands = Menu.commands(FlxG.width,FlxG.height);
        for (i in 0...commands.length)
        {
            card(commands[i],i==4 ? 0xFF422640 : i==5 ? 0xFF154947 : 0xFF1B3452);
            var r = commands[i];
            var text = new FlxText(r.x,r.y+r.height*0.25,r.width,['^','<','v','>','ESC','ENTER'][i],fontSize(23));
            text.setFormat(Paths.font('vcr.ttf'),fontSize(23),0xFFF1F8FF,CENTER);
            text.scrollFactor.set();settings.add(text);
        }
        card(Menu.testButton(FlxG.width,FlxG.height),0xFF154947);
        label(284,592,712,'TEST FULL SCREEN',26,0xFFF1F8FF,CENTER);
        label(284,628,712,'Try the same touch zones used during a song.',15,0xFFA5C5DA,CENTER);
        picker = new HitboxImagePicker((_,text) -> {
            if (closing) return;
            message.text = text;
            refresh();
        });
        #if desktop
        FlxG.mouse.visible = true;
        #end
        refresh();

        card(Menu.testExit(FlxG.width,FlxG.height),0xFF1B3452,testHud);
        label(502,28,276,'BACK TO SETTINGS',22,0xFFF1F8FF,CENTER,testHud);
        label(300,88,680,'Touch several lanes together or slide between them.',15,0xFFA5C5DA,CENTER,testHud);
        testHud.visible = false;
        add(testHud);
    }

    function fontSize(value:Int):Int
        return Std.int(Math.max(10,value*Math.min(FlxG.width/1280,FlxG.height/720)));

    function solid(r:TouchRect,color:Int,?group:FlxGroup):FlxSprite
    {
        var s = new FlxSprite(r.x,r.y).makeGraphic(Std.int(Math.max(1,r.width)),Std.int(Math.max(1,r.height)),color);
        s.scrollFactor.set();(group ?? settings).add(s);return s;
    }

    function card(r:TouchRect,color:Int=0xED102239,?group:FlxGroup):Void
    {
        solid(r,0xFF35627E,group);
        solid({x:r.x+2,y:r.y+2,width:r.width-4,height:r.height-4},color,group);
        solid({x:r.x+2,y:r.y+2,width:r.width-4,height:2},0xFF5AC6CC,group);
    }

    function label(x:Float,y:Float,w:Float,text:String,size:Int,color:Int,
        align:flixel.text.FlxText.FlxTextAlign=LEFT,?group:FlxGroup):FlxText
    {
        var r = Menu.rect(FlxG.width,FlxG.height,x,y,w,0);
        var t = new FlxText(r.x,r.y,r.width,text,fontSize(size));
        t.setFormat(Paths.font('vcr.ttf'),fontSize(size),color,align);
        t.scrollFactor.set();(group ?? settings).add(t);return t;
    }

    function startTest():Void
    {
        var extra = MobileData.extraActions.get(ClientPrefs.data.extraButtons);
        preview = new Hitbox(extra == null ? NONE : extra, false, true);
        preview.inputAllowed = point -> Menu.canTestAt(FlxG.width, FlxG.height, point.x, point.y);
        // The finger that opened the test is already down. Wait for a new touch.
        for (button in preview.members) if (button != null) button.cancelPress();
        settings.visible = false;
        testHud.visible = true;
        heldButton = heldPointer = -1;
        repeatDirection = 0;
        insert(1,preview);
    }

    function endTest():Void
    {
        remove(preview,true);
        preview.destroy();
        preview = null;
        testHud.visible = false;
        settings.visible = true;
    }

    function title(key:String):String return switch(key)
    {
        case 'mode':'Hitbox Mode'; case 'style':'Style'; case 'opacity':'Opacity';
        case 'invisible':'Invisible Hitbox'; case 'colors':'Colors';
        case 'extras':'Extra Actions'; case 'extraPosition':'Extra Actions Position';
        case 'rgbLane':'Color Lane'; case 'red':'Red'; case 'green':'Green'; case 'blue':'Blue';
        case 'import':'Import Image'; case 'imageFit':'Image Fit'; case 'imageTint':'Tint Image';
        default:key;
    }

    function value(key:String):String return switch(key)
    {
        case 'mode':ClientPrefs.data.hitboxMode;
        case 'style':ClientPrefs.data.hitboxStyle;
        case 'opacity':Math.round(ClientPrefs.data.controlsAlpha*100)+'%';
        case 'invisible':ClientPrefs.data.hitboxInvisible ? 'ON' : 'OFF';
        case 'extras':ClientPrefs.data.extraButtons;
        case 'extraPosition':ClientPrefs.data.hitboxPos ? 'BOTTOM' : 'TOP';
        case 'colors':ClientPrefs.data.hitboxColors;
        case 'rgbLane':['Left','Down','Up','Right'][rgbLane];
        case 'red','green','blue':
            var shift = (2-['red','green','blue'].indexOf(key))*8;
            Std.string((ClientPrefs.data.hitboxRGB[rgbLane] >> shift) & 255);
        case 'import':picker != null && picker.busy ? 'WAIT...' : '[ CHOOSE ]';
        case 'imageFit':ClientPrefs.data.hitboxImageFit;
        case 'imageTint':ClientPrefs.data.hitboxImageTint ? 'ON' : 'OFF';
        default:'';
    }

    function help(key:String):String return switch(key)
    {
        case 'mode':'Four Lanes splits the screen into four touch zones. Arrows places four separate buttons near the bottom. Appearance is independent of the layout.';
        case 'style':'Choose Serein Glow or another look. Serein Glow uses our own cool edge lighting and lane markers. Image uses your imported picture.';
        case 'opacity':'Adjust how visible the lanes are, from 0 to 100%. They brighten on press. Zero opacity keeps touch input active.';
        case 'invisible':'Hide the graphics during gameplay while keeping touch input active. This screen keeps the preview visible so you can test it.';
        case 'extras':'Reserve a band for zero, one or two extra actions. The lanes use the remaining space.';
        case 'extraPosition':'Choose the top or bottom edge for the extra actions.';
        case 'colors':'Serein uses our blue, teal and lilac palette. Notes follows your note colors. Classic, Pastel, White and per-lane RGB are also available.';
        case 'rgbLane':'Choose a lane to customize. Red, Green and Blue below change only that lane. All four colors are saved.';
        case 'red','green','blue':'Adjust this component from 0 to 255. Hold left or right for continuous adjustment. The color swatches update immediately.';
        case 'import':'Choose PNG, JPG or WEBP from your device. A valid image switches Style to Image. Cancelling or a bad image keeps the previous picture.';
        case 'imageFit':'Fit keeps the entire image. Fill crops it to cover the zone. Stretch fills the zone without preserving its proportions.';
        case 'imageTint':'ON applies the selected lane colors to the image. OFF keeps its original colors.';
        default:'';
    }

    function refresh():Void
    {
        keys = Menu.rows(ClientPrefs.data.hitboxColors=='RGB',ClientPrefs.data.hitboxStyle=='Image');
        selected = Std.int(Math.max(0,Math.min(keys.length-1,selected)));
        firstRow = Std.int(Math.max(0,Math.min(firstRow,keys.length-Menu.VISIBLE_ROWS)));
        if (selected<firstRow) firstRow=selected;
        if (selected>=firstRow+Menu.VISIBLE_ROWS) firstRow=selected-Menu.VISIBLE_ROWS+1;
        if (ClientPrefs.data.hitboxRGB==null || ClientPrefs.data.hitboxRGB.length<4)
            ClientPrefs.data.hitboxRGB=[0xFF6CAFFF,0xFF55DDE0,0xFFA7A0FF,0xFFFF9CC8];
        for (i in 0...Menu.VISIBLE_ROWS)
        {
            var index = firstRow+i;
            names[i].visible=values[i].visible=index<keys.length;
            bars[i].visible=index<keys.length;
            bars[i].color=index==selected ? 0xFF244E7B : 0xFF122D46;
            if (index>=keys.length) continue;
            names[i].text=title(keys[index]);
            values[i].text=keys[index]=='import' ? value(keys[index]) : '< '+value(keys[index])+' >';
        }
        descriptionTitle.text=title(keys[selected]);
        description.text=help(keys[selected]);
        for (i in 0...4) swatches[i].color=HitboxStyle.laneColor(i);
        page.text=(selected+1)+' / '+keys.length;
    }

    function select(direction:Int):Void
    {
        selected=(selected+direction+keys.length)%keys.length;
        message.text='';refresh();
    }

    function cycle(list:Array<String>,current:String,direction:Int):String
    {
        var index=list.indexOf(current);
        return list[((index<0 ? 0 : index)+direction+list.length)%list.length];
    }

    function change(direction:Int):Void
    {
        if (picker.busy) return;
        var key=keys[selected];
        switch(key)
        {
            case 'mode':
                ClientPrefs.data.hitboxMode=cycle(['Four Lanes','Arrows'],ClientPrefs.data.hitboxMode,direction);
                if (MobileData.save!=null) MobileData.mode=3;
            case 'style':ClientPrefs.data.hitboxStyle=cycle(HitboxStyle.STYLES,ClientPrefs.data.hitboxStyle,direction);
            case 'opacity':ClientPrefs.data.controlsAlpha=Menu.opacity(ClientPrefs.data.controlsAlpha,direction);
            case 'invisible':ClientPrefs.data.hitboxInvisible=!ClientPrefs.data.hitboxInvisible;
            case 'extras':ClientPrefs.data.extraButtons=cycle(['NONE','SINGLE','DOUBLE'],ClientPrefs.data.extraButtons,direction);
            case 'extraPosition':ClientPrefs.data.hitboxPos=!ClientPrefs.data.hitboxPos;
            case 'colors':ClientPrefs.data.hitboxColors=cycle(HitboxStyle.COLOR_MODES,ClientPrefs.data.hitboxColors,direction);
            case 'rgbLane':rgbLane=(rgbLane+direction+4)%4;
            case 'red','green','blue':
                ClientPrefs.data.hitboxRGB[rgbLane]=Menu.setChannel(ClientPrefs.data.hitboxRGB[rgbLane],['red','green','blue'].indexOf(key),direction);
            case 'imageFit':ClientPrefs.data.hitboxImageFit=cycle(HitboxStyle.IMAGE_FITS,ClientPrefs.data.hitboxImageFit,direction);
            case 'imageTint':ClientPrefs.data.hitboxImageTint=!ClientPrefs.data.hitboxImageTint;
            case 'import':picker.browse();refresh();return;
        }
        ClientPrefs.saveSettings();refresh();
    }

    function command(index:Int):Void
    {
        switch(index)
        {
            case 0:select(-1); case 1:change(-1); case 2:select(1); case 3:change(1);
            case 4:close(); case 5:change(1);
        }
    }

    function pointerDown(x:Float,y:Float,id:Int):Void
    {
        if (picker.busy || heldButton>=0) return;
        if (preview != null)
        {
            if (!Menu.canTestAt(FlxG.width,FlxG.height,x,y)) endTest();
            return;
        }
        if (MobileLayout.contains(Menu.testButton(FlxG.width,FlxG.height),x,y))
        {
            startTest();
            return;
        }
        var row=Menu.rowAt(FlxG.width,FlxG.height,x,y);
        if (row>=0 && firstRow+row<keys.length)
        {
            selected=firstRow+row;message.text='';refresh();
            var r=Menu.row(FlxG.width,FlxG.height,row);
            if (x>=r.x+r.width*0.58) change(x<r.x+r.width*0.7 ? -1 : 1);
            return;
        }
        var buttons=Menu.commands(FlxG.width,FlxG.height);
        for (i in 0...buttons.length) if (MobileLayout.contains(buttons[i],x,y))
        {
            command(i);
            if (i<4 && keys[selected]!='import') {heldButton=i;heldPointer=id;touchRepeat=-0.35;}
            break;
        }
    }

    override public function update(elapsed:Float):Void
    {
        if (closing) return;
        picker.update();
        if (!picker.busy)
        {
            if (controls.BACK)
            {
                if (preview != null) endTest();
                else close();
                return;
            }
            if (preview == null)
            {
                if (controls.UI_UP_P) select(-1);
                if (controls.UI_DOWN_P) select(1);
                var direction=controls.UI_LEFT ? -1 : controls.UI_RIGHT ? 1 : 0;
                if (controls.UI_LEFT_P||controls.UI_RIGHT_P) {change(direction);keyboardRepeat=-0.35;}
                if (direction!=repeatDirection) keyboardRepeat=-0.35;
                repeatDirection=direction;
                if (direction!=0 && keys[selected]!='import')
                {
                    keyboardRepeat+=Math.min(0.1,elapsed);
                    if (keyboardRepeat>=0.065) {change(direction);keyboardRepeat=0;}
                }
                if (controls.ACCEPT) change(1);
            }
            var stillHeld=false;
            #if mobile
            for (touch in FlxG.touches.list)
            {
                touch.getScreenPosition(FlxG.camera,cursor);
                if (touch.justPressed)
                {
                    var before = preview;
                    pointerDown(cursor.x,cursor.y,touch.touchPointID);
                    if (before != preview) return;
                }
                if (heldPointer==touch.touchPointID && touch.pressed && heldButton>=0)
                    stillHeld=MobileLayout.contains(Menu.commands(FlxG.width,FlxG.height)[heldButton],cursor.x,cursor.y);
            }
            #else
            FlxG.mouse.getScreenPosition(FlxG.camera,cursor);
            if (FlxG.mouse.justPressed) pointerDown(cursor.x,cursor.y,-2);
            if (heldPointer==-2 && FlxG.mouse.pressed && heldButton>=0)
                stillHeld=MobileLayout.contains(Menu.commands(FlxG.width,FlxG.height)[heldButton],cursor.x,cursor.y);
            #end
            if (!stillHeld) {heldButton=-1;heldPointer=-1;}
            else
            {
                touchRepeat+=Math.min(0.1,elapsed);
                if (touchRepeat>=0.065) {command(heldButton);touchRepeat=0;}
            }
        }
        else {heldButton=-1;heldPointer=-1;repeatDirection=0;}
        if (!closing) super.update(elapsed);
    }

    override function close():Void
    {
        if (picker!=null && picker.busy) return;
        closing=true;
        ClientPrefs.saveSettings();
        mobile.backend.MobileControls.releaseKeys();
        super.close();
    }
}
