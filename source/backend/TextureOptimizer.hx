package backend;

import openfl.display.BitmapData;

/** Keep the public hook for older mods. AssetCache handles GPU uploads. */
class TextureOptimizer
{
    public static function optimize(bitmap:BitmapData, ?forceTier:Int = -1):BitmapData
    {
        // Only AssetCache knows whether the GPU upload has succeeded.
        // A memory tier alone is never enough to discard the source pixels.
        return bitmap;
    }
    
    /**
     * Get recommended antialiasing setting based on tier
     */
    public static inline function shouldUseAntialiasing():Bool
    {
        return true;
    }
    
    /**
     * Get recommended max sprite count based on tier
     */
    public static function getMaxSpriteCount():Int
    {
        return 500;
    }
    
    /**
     * Check if we should skip a sprite due to performance
     */
    public static function shouldSkipSprite(currentCount:Int):Bool
    {
        return currentCount >= getMaxSpriteCount();
    }
}
