package serein.converter;

import haxe.Json;
import haxe.io.Path;
import sys.FileSystem;
import sys.io.File;
import serein.converter.ModArchive.ModOutput;
import serein.editor.SereinCutsceneIntro;
using StringTools;

typedef ModPlan = {var name:String;var root:String;var outputs:Array<ModOutput>;var report:Dynamic;}

/** V-Slice mod-folder conversion, with an explicit disposition for every input file. */
class ModConverter {
    static final standardDifficulties = ['easy', 'normal', 'hard', 'erect', 'nightmare'];

    static function compareDifficulty(a:String, b:String):Int {
        var ai = standardDifficulties.indexOf(a);
        var bi = standardDifficulties.indexOf(b);
        if (ai == -1 && bi == -1) return Reflect.compare(a, b);
        return (ai == -1 ? standardDifficulties.length : ai) - (bi == -1 ? standardDifficulties.length : bi);
    }

    public static function scan(selected:String, chartPackage:Bool = false, ?weekNamespace:String):ModPlan {
        if (weekNamespace != null && !ModArchive.isImportId(weekNamespace)) throw 'Invalid week namespace.';
        selected=Path.normalize(FileSystem.fullPath(selected));
        var all=ModArchive.files(selected),roots=new Map<String,Bool>();
        var fnfc = chartPackage ? FnfcImport.index(selected, all) : null;
        var installation = chartPackage ? null : VSliceInstallationLayout.index(all);
        var mapped = fnfc != null ? fnfc.paths : installation != null ? installation.paths : null;
        if (mapped != null) {
            all = [for (path in mapped.keys()) path];
            all.sort(Reflect.compare);
        }
        var pattern=~/^((?:.*\/)?)data\/songs\/([^\/]+)\/([^\/]+)-chart(?:-([^\/]+))?\.json$/;
        for(p in all)if(pattern.match(p) && pattern.matched(2)==pattern.matched(3))roots.set(pattern.matched(1),true);
        var candidates=[for(k in roots.keys())k];
        if(candidates.length!=1)throw candidates.length==0?'No V-Slice song charts found. Choose the mod folder containing data/songs.':'Several mod roots found. Select one mod folder.';
        var prefix=candidates[0],root=Path.normalize(Path.join([selected,prefix])),paths=all.filter(p->p.startsWith(prefix)).map(p->p.substr(prefix.length));
        var index=new Map<String,String>();
        for(p in paths){var key=p.toLowerCase();if(index.exists(key))throw 'Case-insensitive path collision: '+p;index.set(key,p);}
        var outputs:Array<ModOutput>=[],destinations=new Map<String,ModOutput>(),dispositions=new Map<String,Dynamic>();
        var reportFiles:Array<Dynamic>=[],scripts:Array<Dynamic>=[],warnings:Array<Dynamic>=[],errors:Array<Dynamic>=[];
        var sourceFormat = installation != null ? (installation.mobile ? 'V-Slice Android assets' : 'V-Slice Preview #4') : fnfc == null ? 'V-Slice' : 'V-Slice (.fnfc)';
        var report:Dynamic={sourceFormat:sourceFormat,target:'Serein',sourceRoot:installation==null?prefix:installation.root,reference:'BrenninhoTools/V-Converter v0.0.2',
            songs:0,chartOnlySongs:0,charts:0,notes:0,characters:0,stages:0,weeks:0,storyWeeks:0,incompleteStoryWeeks:0,intros:0,endings:0,assets:0,compressedTextures:0,manualScripts:0,unmappedEvents:0,files:reportFiles,warnings:warnings,errors:errors,scripts:scripts,
            picoMixes:0,bfMixes:0,erectMixes:0,
            gameplayTestedPC:false,gameplayTestedAndroid:false};
        report.chartParser = #if moonchart 'Moonchart FNFVSlice' #else 'Haxe JSON' #end;
        report.tracks = [];
        function full(p:String):String return mapped==null?Path.join([root,p]):Path.join([selected,mapped.get(prefix+p)]);
        function readText(p:String):String {
            var path=full(p);
            if(FileSystem.stat(path).size>64*1024*1024)throw 'JSON exceeds 64 MiB.';
            return File.getContent(path);
        }
        function read(p:String):Dynamic return ChartConverter.parse(readText(p));
        function find(p:String):String return index.get(p.toLowerCase());
        function disposition(p:String,status:String,message:String,?out:Array<String>):Void {
            dispositions.set(p,{source:mapped==null?p:mapped.get(prefix+p),status:status,message:message,outputs:out==null?[]:out});
        }
        function put(path:String,source:String,text:String):Void {
            path=ModArchive.safe(path);var key=path.toLowerCase(),old=destinations.get(key);
            if(old!=null){if(old.path==path&&old.source==source&&old.text==text)return;throw 'Output filename collision: '+path;}
            var item:ModOutput={path:path,source:source,text:text};destinations.set(key,item);outputs.push(item);
        }
        function json(path:String,data:Dynamic):Void put(path,null,Json.stringify(data,null,'  '));
        function preserve(p:String,category:String='source'):Void put('_serein/'+category+'/'+p,full(p),null);
        function issue(p:String,e:Dynamic):Void {errors.push({file:p,message:Std.string(e)});disposition(p,'failed',Std.string(e));}
        function resolvedImage(image:String):String {
            var actual=find('images/'+image+'.png');
            if(actual==null && installation!=null && !installation.mobile && image=='phillyStreets/erect/phillyForegroundCity')
                actual=find('images/gameplay/stages/phillyStreetsErect/philly-foreground-city.png');
            if(actual==null)throw 'Required image is missing: images/'+image+'.png';
            return actual.substr(7,actual.length-11);
        }
        var validatedAtlases=new Map<String,String>();
        function animateAtlas(image:String):String {
            if(validatedAtlases.exists(image))return validatedAtlases.get(image);
            var actual=find('images/'+image+'/Animation.json');
            if(actual==null)throw 'Animate timeline is missing: '+image;
            var folder=Path.directory(actual);
            var page=~/^spritemap(?:[0-9]+)?\.json$/i;
            var maps=[for(path in paths) if(Path.directory(path)==folder && page.match(Path.withoutDirectory(path))) path];
            if(maps.length==0)throw 'Animate texture map is missing: '+image;
            for(path in maps) {
                read(path);
                var name=Path.withoutExtension(Path.withoutDirectory(path))+'.png';
                if(find(folder+'/'+name)==null)throw 'Animate bitmap is missing: '+image+'/'+name;
            }
            var name=folder.substr('images/'.length);
            validatedAtlases.set(image,name);
            return name;
        }
        // Copy passive resources; executable source is always kept outside active script folders.
        var characterIcon=~/^images\/gameplay\/characters\/[^\/]+\/(icon-[A-Za-z0-9_-]+\.png)$/;
        for(p in paths) {
            var ext=Path.extension(p).toLowerCase(),top=p.split('/')[0].toLowerCase();
            if(['hxc','hx','hxs','hscript','sscript','sscript24','hscript270','lua'].contains(ext)) {
                preserve(p,'manual');report.manualScripts++;
                scripts.push({file:p,output:'_serein/manual/'+p,issues:ModContent.audit(File.getContent(full(p)))});
                disposition(p,'manual','Source preserved; no unverified executable script was activated.',['_serein/manual/'+p]);
            } else if(ext=='astc') {
                preserve(p,'textures');report.compressedTextures++;
                disposition(p,'manual','ASTC texture retained; a runtime-loadable texture is needed.',['_serein/textures/'+p]);
            } else if(['images','music','sounds','fonts','videos','shaders','models3d','stages3d'].contains(top)) {
                put(p,full(p),null);report.assets++;
                var copied=[p];
                if(characterIcon.match(p)) {
                    var target='images/icons/'+characterIcon.matched(1);
                    if(find(target)==null && !destinations.exists(target.toLowerCase())) {
                        put(target,full(p),null);
                        copied.push(target);
                    }
                }
                disposition(p,'copied','Resource bytes preserved.',copied);
            } else if(top=='songs')disposition(p,'pending','Audio path mapping pending.');
            else {preserve(p);disposition(p,'preserved','Original preserved for review.',['_serein/source/'+p]);}
        }
        var roles=new Map<String,String>(),metadata=new Map<String,Dynamic>();
        for(p in paths)if(p.startsWith('data/songs/') && p.indexOf('-metadata')>=0 && p.endsWith('.json'))try {
            var meta=read(p);metadata.set(p,meta);
            if(meta.playData!=null && meta.playData.characters!=null)for(role in ['player','opponent','girlfriend']) {
                var id=ModContent.text(Reflect.field(meta.playData.characters,role));
                if(id!='') {
                    var mapped=role=='girlfriend'?'gf':role;
                    if(roles.exists(id)&&roles.get(id)!=mapped)warnings.push({file:p,message:'Character '+id+' is used in several slots; check placement.'});
                    else roles.set(id,mapped);
                }
            }
        } catch(e:Dynamic)issue(p,e);
        var customStages=new Map<String,Bool>();
        for(p in paths)if(p.startsWith('data/stages/')&&p.endsWith('.json')) {
            try {
                var local:Array<String>=[],stage=ModContent.stage(read(p),local),id=p.substr(12,p.length-17);
                for(o in (cast stage.objects:Array<Dynamic>))if(o.image!=null)
                    o.image=o.atlasType=='animate'?animateAtlas(o.image):resolvedImage(o.image);
                var dest='stages/'+id+'.json';json(dest,stage);customStages.set(id,true);report.stages++;
                disposition(p,'converted','Stage props and character layers converted.',[dest,'_serein/source/'+p]);
                for(w in local)warnings.push({file:p,message:w});
            } catch(e:Dynamic)issue(p,e);
        }
        for(p in paths)if(p.startsWith('data/characters/')&&p.endsWith('.json')) {
            try {
                var raw=read(p),id=p.substr(16,p.length-21),role=roles.get(id);
                if(role==null)role=id.startsWith('bf')?'player':id.startsWith('gf')?'gf':'opponent';
                var animate=ModContent.usesAnimate(raw);
                var image=ModContent.image(raw.assetPath),extension=raw.renderType=='packer'?'.txt':'.xml';
                var atlas=animate?null:find('images/'+image+extension),local:Array<String>=[];
                var character=ModContent.character(raw,role,atlas==null?null:File.getContent(full(atlas)),local);
                var animations:Array<Dynamic>=character.animations;
                if(animate) {
                    character.image=animateAtlas(character.image);
                    for(animation in animations) if(animation.atlasPath!=null) {
                        var path:String=animation.atlasPath;
                        animation.atlasPath=find('images/'+path+'.xml')!=null?resolvedImage(path):animateAtlas(path);
                    }
                } else {
                    var primary=resolvedImage(character.image),sheets=[primary];
                    for(animation in animations) {
                        animation.atlasPath=animation.atlasPath==null?primary:resolvedImage(animation.atlasPath);
                        if(!sheets.contains(animation.atlasPath))sheets.push(animation.atlasPath);
                    }
                    character.image=sheets.join(',');
                    if(sheets.length==1)for(animation in animations) Reflect.deleteField(animation,'atlasPath');
                }
                if(character.healthicon=='')character.healthicon=id;
                var icon=find('images/icons/'+character.healthicon+'.png');
                var legacyIcon='images/icons/icon-'+character.healthicon+'.png';
                if(icon!=null && !destinations.exists(legacyIcon.toLowerCase()))put(legacyIcon,full(icon),null);
                var dest='characters/'+id+'.json';json(dest,character);report.characters++;
                disposition(p,'converted',animate?'Animate character converted. Check placement in gameplay.':'Character atlases and placement converted.',[dest,'_serein/source/'+p]);
                for(w in local)warnings.push({file:p,message:w});
            } catch(e:Dynamic)issue(p,e);
        }
        var songs=new Map<String,Dynamic>(),audioUsed=new Map<String,Bool>(),chartIds=new Map<String,Bool>();
        var erectTargets = new Map<String, String>();
        function copyAudio(id:String,variation:String,target:String,meta:Dynamic):{instrumental:Bool,vocals:Bool} {
            var chars:Dynamic=meta.playData == null || meta.playData.characters == null ? {} : meta.playData.characters;
            var songPath = 'songs/' + id + '/';
            function audio(name:String,fallback:Bool=false):String {
                var suffix=variation==''?'':'-'+variation;
                var path=find(songPath+name+suffix+'.ogg');
                if(path==null&&fallback)path=find(songPath+name+'.ogg');return path;
            }
            function variantVoice(character:String):String {
                var suffixes = variation == '' ? [''] : ['-' + variation, ''];
                for (suffix in suffixes) {
                    var name = character;
                    while (name != '') {
                        var path = find(songPath + 'Voices-' + name + suffix + '.ogg');
                        if (path != null) return path;
                        var separator = name.lastIndexOf('-');
                        name = separator < 0 ? '' : name.substr(0, separator);
                    }
                }
                return null;
            }
            function copy(source:String,name:String):Void {
                if(source!=null){put('songs/'+target+'/'+name+'.ogg',full(source),null);audioUsed.set(source,true);
                    var existing=dispositions.get(source),paths:Array<String>=existing!=null&&existing.status=='copied'?existing.outputs:[];
                    paths.push('songs/'+target+'/'+name+'.ogg');disposition(source,'copied','Audio mapped to Serein song path.',paths);}
            }
            var instrumental=ModContent.text(chars.instrumental).trim();
            var inst = if (fnfc != null) audio('Inst')
                else if (instrumental != '') find(songPath + 'Inst-' + instrumental + '.ogg')
                else audio('Inst', true);
            if(inst==null) {
                errors.push({file:'songs/'+id,message:'No matching OGG instrumental for '+target});
                return {instrumental:false,vocals:false};
            }
            copy(inst,'Inst');
            var any=false;
            var silent = chars.playerVocals != null && chars.opponentVocals != null
                && ModContent.list(chars.playerVocals).length == 0 && ModContent.list(chars.opponentVocals).length == 0;
            var mixedVariant = variation == '' || silent ? null : audio('Voices');
            for(role in ['player','opponent']) {
                var declared=Reflect.field(chars,role+'Vocals');
                var fallback=role=='player'?'bf':'dad';
                var character = ModContent.text(Reflect.field(chars, role), fallback);
                var names=declared==null?[character]:ModContent.list(declared);
                var found:String=null;
                for(name in names)if(name!=null){found=audio('Voices-'+name);if(found!=null)break;}
                // Prefer exact names across all candidates before trying shared stems.
                if (found == null && variation != '' && mixedVariant == null)
                    for (name in names) if (name != null) {
                        found = find(songPath + 'Voices-' + name + '.ogg');
                        if (found != null) break;
                    }
                if (installation != null && found == null && declared == null && mixedVariant == null)
                    found = variantVoice(character);
                if (names.length > 1)
                    warnings.push({file:songPath,message:'Multiple '+role+' vocal stems declared. Only one stem can be played per role.'});
                if(found!=null){copy(found,role=='player'?'Voices-Player':'Voices-Opponent');any=true;}
            }
            if (!any && !silent) {
                var shared=audio('Voices',true);copy(shared,'Voices');any=shared!=null;
            }
            report.tracks.push({id:target, variation:variation, instrumental:inst, vocals:any});
            return {instrumental:true,vocals:any};
        }
        function copyCutscene(id:String,suffix:String,target:String,ending:Bool):Void {
            var phase=ending?'ending':'intro';
            var source=find('data/songs/'+id+'/'+id+'-'+phase+suffix+'.json');
            if (source==null) return;
            try {
                var intro=SereinCutsceneIntro.read(readText(source));
                var video=SereinCutsceneIntro.fileName(intro.clip);
                if(find('videos/'+video)==null) throw 'Missing video asset '+video;
                var output='data/'+target+'/'+(ending?SereinCutsceneIntro.ENDING_FILE_NAME:SereinCutsceneIntro.FILE_NAME);
                put(output,null,SereinCutsceneIntro.write(intro));
                disposition(source,'converted','Explicit video '+phase+' mapped to the song variation.',[output,'_serein/source/'+source]);
                if(ending)report.endings++;else report.intros++;
            } catch(e:Dynamic) issue(source,e);
        }
        for(p in paths)if(pattern.match(p) && pattern.matched(1)=='') {
            var id=pattern.matched(2),variation=pattern.matched(4);if(variation==null)variation='';
            var suffix=variation==''?'':'-'+variation,metaPath='data/songs/'+id+'/'+id+'-metadata'+suffix+'.json';
            try {
                var actual=find(metaPath);if(actual==null)throw 'Matching metadata is missing: '+metaPath;
                var meta=metadata.get(actual);if(meta==null)meta=read(actual);
                var converted=ChartConverter.convert(read(p),meta),target=ChartConverter.slug(id+suffix),diffs=[for(k in converted.charts.keys())k];diffs.sort(Reflect.compare);
                if(chartIds.exists(target))throw 'Song/variation filename collision: '+target;
                chartIds.set(target,true);
                var audio=copyAudio(id,variation,target,meta),written:Array<String>=[];
                for(diff in diffs) {
                    var chart=converted.charts.get(diff);chart.song=target;chart.needsVoices=audio.vocals;
                    if(meta.playData!=null&&customStages.exists(ModContent.text(meta.playData.stage)))chart.stage=meta.playData.stage;
                    var dest='data/'+target+'/'+target+(diff=='normal'?'':'-'+ChartConverter.slug(diff))+'.json';
                    if(!audio.instrumental) dest='_serein/chart-only/'+dest;
                    json(dest,chart);written.push(dest);report.charts++;
                }
                if(audio.instrumental) {
                    report.songs++;
                    songs.set(target,{id:target,variation:variation,name:ModContent.text(meta.songName,id),icon:ModContent.text(meta.playData.characters==null?null:meta.playData.characters.opponent,'face'),difficulties:diffs});
                    if (variation == 'erect') erectTargets.set(ChartConverter.slug(id), target);
                    copyCutscene(id,suffix,target,false);
                    copyCutscene(id,suffix,target,true);
                } else report.chartOnlySongs++;
                report.notes+=converted.noteCount;report.unmappedEvents+=converted.unsupported.length;
                json('_serein/unsupported-events/'+target+'.json',converted.unsupported);
                for(w in converted.warnings)warnings.push({file:p,message:w});
                disposition(p,audio.instrumental?'converted':'chart-only',audio.instrumental?'All chart difficulties converted.':'All chart difficulties retained for editing. Instrumental required for play.',written.concat(['_serein/source/'+p]));
            } catch(e:Dynamic)issue(p,e);
        }
        if(report.charts==0)throw 'No song charts could be converted. Check matching chart/metadata files.';
        var weekIds:Array<String>=[];
        var achievements:Array<Dynamic>=[];
        function week(id:String,name:String,ids:Array<String>,story:Bool,visible:Bool):Bool {
            var rows:Array<Dynamic>=[],diffs:Array<String>=[];
            var alternates = new Map<String, Map<String, String>>();
            for(songId in ids) {
                var info=songs.get(songId);
                var alternateId = story ? erectTargets.get(songId) : null;
                var alternate = alternateId == null ? null : songs.get(alternateId);
                if(info==null && alternate==null) {
                    warnings.push({file:id,message:'Week song needs a playable chart and instrumental: '+songId});
                    return false;
                }
                rows.push([songId, info == null ? alternate.icon : info.icon, [146,113,253]]);
                var available:Array<String> = info == null ? [] : (cast info.difficulties:Array<String>).copy();
                if (alternate != null) {
                    var routes = new Map<String, String>();
                    for (difficulty in (cast alternate.difficulties:Array<String>)) {
                        if (available.contains(difficulty)) continue;
                        available.push(difficulty);
                        routes.set(difficulty, alternateId);
                    }
                    alternates.set(songId, routes);
                }
                diffs=rows.length==1?available.copy():diffs.filter(available.contains);
            }
            if(rows.length==0)return false;
            if(diffs.length==0) {
                warnings.push({file:id,message:'Week songs have no shared difficulty. Individual charts are available in Freeplay.'});
                return false;
            }
            if (installation != null) diffs.sort(compareDifficulty);
            var data=ModContent.week(name,rows,diffs,story&&visible);
            data.hideFreeplay=story;
            var variants = {};
            for (songId in alternates.keys()) {
                var routes = {};
                for (difficulty in diffs) {
                    var alternate = alternates.get(songId).get(difficulty);
                    if (alternate != null) Reflect.setField(routes, difficulty, alternate);
                }
                if (Reflect.fields(routes).length > 0) Reflect.setField(variants, songId, routes);
            }
            if (Reflect.fields(variants).length > 0) data.storySongVariants = variants;
            json('weeks/'+id+'.json',data);weekIds.push(id);report.weeks++;
            if (story && visible) {
                report.storyWeeks++;
                // PlayState's existing no-miss check uses the exact week ID.
                if (weekNamespace != null && diffs.contains('hard'))
                    achievements.push({save:id+'_nomiss',name:name+' • Full Combo',
                        description:'Finish '+name+' on Hard without a miss or difficulty change.'});
            }
            return true;
        }
        var weekPrefix=installation==null?'':installation.mobile?'mobile-':'preview4-';
        if (weekNamespace != null) weekPrefix = weekNamespace + '-' + weekPrefix;
        var levelPaths = paths.filter(p -> p.startsWith('data/levels/') && p.endsWith('.json'));
        if (installation != null) levelPaths.sort(VSliceInstallationLayout.compareLevels);
        var levelOrder = find('data/levelOrder.txt');
        if (levelOrder != null) {
            var ordered = [];
            for (line in readText(levelOrder).split('\n')) {
                var id = line.trim();
                if (id == '' || id.startsWith('#')) continue;
                var path = find('data/levels/' + id + '.json');
                if (!~/^[a-zA-Z0-9_-]+$/.match(id) || !levelPaths.contains(path) || ordered.contains(path))
                    throw 'Invalid, missing or repeated level in data/levelOrder.txt: ' + id;
                ordered.push(path);
            }
            levelPaths = ordered.concat(levelPaths.filter(path -> !ordered.contains(path)));
        }
        for(p in levelPaths)try {
            var level=read(p),id=p.substr(12,p.length-17),ids:Array<String>=[];
            for(value in ModContent.list(level.songs))ids.push(ChartConverter.slug(ModContent.text(value)));
            var weekId=weekPrefix+(weekNamespace==null?'':'story-')+id;
            var ready=week(weekId,ModContent.text(level.name,id),ids,true,level.visible!=false);
            if (!ready && level.visible != false) report.incompleteStoryWeeks++;
            var written=['_serein/source/'+p];
            if(ready)written.unshift('weeks/'+weekId+'.json');
            disposition(p,ready?'converted':'preserved','Level song list checked. Custom menu props need review.',written);
            if(ModContent.list(level.props).length>0)warnings.push({file:p,message:'Custom menu character props require a manual port.'});
            if(ready&&level.titleAsset!=null){var title=find('images/'+ModContent.text(level.titleAsset)+'.png');if(title!=null)put('images/storymenu/'+weekId+'.png',full(title),null);}
        } catch(e:Dynamic) {
            report.incompleteStoryWeeks++;
            issue(p,e);
        }
        // Each Freeplay entry advertises only the charts that belong to that song and variation.
        var ids=[for(k in songs.keys())k];ids.sort(Reflect.compare);
        for (id in ids) {
            var song=songs.get(id);
            var songName:String = song.name;
            var mix:String = switch (song.variation) {
                case 'pico': report.picoMixes++; 'Pico Mix';
                case 'bf': report.bfMixes++; 'BF Mix';
                case 'erect': report.erectMixes++; 'Erect Mix';
                default: song.variation;
            };
            var title = mix == '' || songName.toLowerCase().endsWith('(' + mix.toLowerCase() + ')') ? songName : songName + ' (' + mix + ')';
            var freeplayPrefix=installation==null && weekNamespace==null?'serein-imported-':weekPrefix+'freeplay-';
            week(freeplayPrefix+id,title,[id],false,true);
        }
        report.achievements = achievements.length;
        if (achievements.length > 0) json('data/achievements.json', achievements);
        put('weeks/weekList.txt',null,weekIds.join('\n')+'\n');
        var name=installation!=null?sourceFormat+' import':fnfc==null?Path.withoutDirectory(root):fnfc.name,description='Converted V-Slice mod. Review conversion-report.json before play.';
        var pack=find('_polymod_meta.json');
        if(pack!=null)try {var meta=read(pack);name=ModContent.text(meta.title,name);description=ModContent.text(meta.description,description);}catch(e:Dynamic)warnings.push({file:pack,message:Std.string(e)});
        for(p in paths)if(p.startsWith('songs/')&&!audioUsed.exists(p)){preserve(p,'unused-audio');disposition(p,'preserved','Unused source audio preserved.',['_serein/unused-audio/'+p]);}
        report.requiresManualPort=errors.length>0||report.incompleteStoryWeeks>0||report.manualScripts>0||report.unmappedEvents>0||report.compressedTextures>0;
        json('pack.json',{name:name,description:description+(report.requiresManualPort?' [Manual port work remains; see report.]':''),runsGlobally:false});
        for(p in paths)reportFiles.push(dispositions.get(p));
        json('conversion-report.json',report);
        put('licenses/V-Converter-MIT.txt',null,ConverterLicense.TEXT);
        put('CONVERSION_README.txt',null,'V-Slice -> Serein mod conversion\nExtract this ZIP into one folder inside mods/.\nOriginal input was not changed.\nRead conversion-report.json; unsupported scripts are inactive under _serein/manual/.\nPC/Android gameplay has not been tested by the converter.\n');
        return {name:name,root:root,outputs:outputs,report:report};
    }
}
