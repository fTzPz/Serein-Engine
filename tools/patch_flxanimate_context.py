#!/usr/bin/env python3
"""Support GPU and software atlas rendering in the pinned flxanimate 4.0.0.

Ordinary atlas rendering remains available on software renderers. GPU-only
filters are deferred until an OpenGL context exists, without changing metadata.
"""
from pathlib import Path
import sys


def patch(root):
    path = Path(root) / 'flxanimate/FlxAnimate.hx'
    text = path.read_text(encoding='utf-8')
    old = 'var renderer:FlxAnimateFilterRenderer = new FlxAnimateFilterRenderer();'
    new = '''var renderer:FlxAnimateFilterRenderer;

	static var sereinMissingContextReported:Bool = false;
	function sereinFilterRendererAvailable():Bool
	{
		var stage = FlxG.game == null ? null : FlxG.game.stage;
		var context = stage == null ? null : stage.context3D;
		@:privateAccess
		var available = context != null && context.__context != null && context.__context.webgl != null;
		if (!available)
		{
			renderer = null;
			if (!sereinMissingContextReported)
			{
				sereinMissingContextReported = true;
				trace('Serein: Animate GPU filters deferred until an OpenGL context is available.');
			}
			return false;
		}
		if (renderer == null) renderer = new FlxAnimateFilterRenderer();
		return true;
	}'''
    draw = 'camera.drawPixels(limb, null, matrix, colorTransform, blendMode, (!filterin) ? antialiasing : true, this.shader);'
    software_draw = '''if (FlxG.renderBlit)
				drawSoftwareLimb(camera, limb, matrix, colorTransform, blendMode);
			else
				''' + draw
    cull = 'function limbOnScreen(limb:FlxFrame, m:FlxMatrix, ?Camera:FlxCamera = null)'
    software_limb = '''var softwareAtlas:FlxFramesCollection;
	var softwareFrames:Map<FlxFrame, BitmapData>;

	function drawSoftwareLimb(camera:FlxCamera, limb:FlxFrame, matrix:FlxMatrix, color:ColorTransform, blend:BlendMode):Void
	{
		if (softwareFrames == null || softwareAtlas != frames)
		{
			clearSoftwareFrames();
			softwareAtlas = frames;
			softwareFrames = [];
		}

		// Blit cameras need a bitmap with the atlas frame already cropped and rotated.
		var pixels = softwareFrames.get(limb);
		if (pixels == null)
		{
			pixels = limb.paint();
			softwareFrames.set(limb, pixels);
		}

		if (camera._useBlitMatrix)
			matrix.concat(camera._blitMatrix);
		else
			matrix.translate(-camera.viewMarginLeft, -camera.viewMarginTop);
		camera.buffer.draw(pixels, matrix, color, blend, null, antialiasing || camera.antialiasing);
	}

	function clearSoftwareFrames():Void
	{
		if (softwareFrames == null) return;
		for (pixels in softwareFrames)
			pixels.dispose();
		softwareFrames = null;
		softwareAtlas = null;
	}

	''' + cull
    legacy_software_limb = software_limb
    software_limb = software_limb.replace(
        'var softwareFrames:Map<FlxFrame, BitmapData>;',
        '''var softwareFrames:Map<FlxFrame, BitmapData>;
	var softwareTint:BitmapData;
	static final softwareBitmapOrigin:Point = new Point();''')
    software_limb = software_limb.replace(
        '''if (camera._useBlitMatrix)
			matrix.concat(camera._blitMatrix);
		else
			matrix.translate(-camera.viewMarginLeft, -camera.viewMarginTop);
		camera.buffer.draw(pixels, matrix, color, blend, null, antialiasing || camera.antialiasing);''',
        '''// Apply tint to the frame, as FlxSprite does, before using the camera's blit path.
		if (color != null && !color.__isDefault(false))
		{
			if (softwareTint == null || softwareTint.width != pixels.width || softwareTint.height != pixels.height)
			{
				if (softwareTint != null) softwareTint.dispose();
				softwareTint = new BitmapData(pixels.width, pixels.height, true, 0);
			}
			var bounds = pixels.rect;
			softwareTint.copyPixels(pixels, bounds, softwareBitmapOrigin);
			softwareTint.colorTransform(bounds, color);
			pixels = softwareTint;
		}
		camera.drawPixels(limb, pixels, matrix, null, blend, antialiasing);''')
    software_limb = software_limb.replace(
        'if (softwareFrames == null) return;',
        '''if (softwareTint != null)
		{
			softwareTint.dispose();
			softwareTint = null;
		}
		if (softwareFrames == null) return;''')
    text = text.replace(legacy_software_limb, software_limb, 1)
    bounds = 'limb.frame.copyToFlash(rect);\n\n\t\trect.offset(-rect.x, -rect.y);'
    software_bounds = '''if (FlxG.renderBlit)
			rect.setTo(0, 0, limb.sourceSize.x, limb.sourceSize.y);
		else
		{
			limb.frame.copyToFlash(rect);
			rect.offset(-rect.x, -rect.y);
		}'''
    destroy = 'override function destroy()\n\t{'
    skip = 'var skipFilters = anim.metadata.skipFilters || FlxG.renderBlit || !sereinFilterRendererAvailable();'
    text = text.replace('var skipFilters = anim.metadata.skipFilters || !sereinFilterRendererAvailable();', skip, 1)
    changes = [(old, new),
               ('var skipFilters = anim.metadata.skipFilters;', skip),
               ('if (layer._clipper != null)', 'if (layer._clipper != null && !skipFilters)'),
               (draw, software_draw),
               (cull, software_limb),
               (bounds, software_bounds),
               (destroy, destroy + '\n\t\tclearSoftwareFrames();')]
    for before, after in changes:
        if after not in text and text.count(before) != 1:
            raise RuntimeError('Unexpected pinned flxanimate source: ' + before)
    for before, after in changes:
        if after not in text:
            text = text.replace(before, after, 1)
    path.write_text(text, encoding='utf-8')
    print('Patched pinned Animate for deferred GPU filters and software atlas drawing')


if __name__ == '__main__':
    patch(sys.argv[1])
