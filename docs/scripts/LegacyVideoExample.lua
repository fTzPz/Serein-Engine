-- Example of an old hxCodec API inside runHaxeCode.
-- Put intro.mp4 in mods/YourMod/videos and this script in the song's data folder.
-- For a plain opening cutscene, the built-in startVideo('intro') is simpler.
local playedIntro = false

function onStartCountdown()
    if not playedIntro and isStoryMode then
        playedIntro = true
        addHaxeLibrary('FlxVideoSprite', 'hxcodec.flixel')
        runHaxeCode([[
            var legacyVideo = new FlxVideoSprite();
            game.add(legacyVideo);
            setVar("legacyVideoExample", legacyVideo);
            legacyVideo.bitmap.onTextureSetup.add(function() {
                legacyVideo.setGraphicSize(FlxG.width);
                legacyVideo.updateHitbox();
                legacyVideo.screenCenter();
            });
            var done = false;
            var finish = function() {
                if (done) return;
                done = true;
                game.remove(legacyVideo);
                legacyVideo.destroy();
                removeVar("legacyVideoExample");
                // Defer so Lua can return Function_Stop first.
                new FlxTimer().start(0.001, function(timer) game.startCountdown());
            };
            legacyVideo.finishCallback = finish;
            legacyVideo.bitmap.onEncounteredError.add(finish);
            if (legacyVideo.play(Paths.video("intro.mp4")) != 0) finish();
        ]])
        return Function_Stop
    end
    return Function_Continue
end

function onDestroy()
    runHaxeCode([[
        var legacyVideo = getVar("legacyVideoExample");
        if (legacyVideo != null) {
            legacyVideo.destroy();
            removeVar("legacyVideoExample");
        }
    ]])
end
