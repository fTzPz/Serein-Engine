package backend.serein3d;

#if SEREIN_3D
import away3d.loaders.parsers.*;
import openfl.geom.Vector3D;

/** Byte loading does not retain the filename. Some Away3D parsers, notably
 * MD5MeshParser, deliberately return false from supportsData. Select the
 * declared format explicitly instead of relying on byte auto-detection. */
@:access(away3d.loaders.parsers.ParserBase)
class SceneModelParser
{
    public static function model(path:String):ParserBase
    {
        var extension = haxe.io.Path.extension(SceneDefinition.relativePath(path)).toLowerCase();
        return switch (extension)
        {
            case 'obj': new GuardedOBJParser();
            case 'awd': new GuardedAWDParser();
            case 'dae': new GuardedDAEParser();
            case 'md2': new GuardedMD2Parser();
            case 'md5mesh': new GuardedMD5MeshParser();
            case '3ds': new GuardedMax3DSParser();
            case 'ac': new GuardedAC3DParser();
            case 'dxf': new GuardedDXFParser();
            default: throw 'Unsupported 3D model format: ' + extension;
        };
    }

    public static function animation(path:String):ParserBase
    {
        if (haxe.io.Path.extension(SceneDefinition.relativePath(path)).toLowerCase() != 'md5anim')
            throw 'External 3D animation must be a local .md5anim file';
        // The pinned MD5AnimParser adds a -90 degree Y rotation which its
        // MD5MeshParser does not. Cancel it so the rest pose matches the
        // mesh inverse bind matrices, including non-origin root joints.
        return new GuardedMD5AnimParser();
    }

    /** The pinned parsers may throw from their timer callback instead of
     * emitting PARSE_ERROR. Convert those exceptions into the same handled
     * failure path as loader errors. */
    public static function failed(parser:ParserBase, error:Dynamic):Bool
    {
        parser.parsingFailure = true;
        parser.dieWithError(Std.string(error));
        return false;
    }
}

private class GuardedOBJParser extends OBJParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedAWDParser extends AWDParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedDAEParser extends DAEParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedMD2Parser extends MD2Parser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedMD5MeshParser extends MD5MeshParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedMax3DSParser extends Max3DSParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedAC3DParser extends AC3DParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedDXFParser extends DXFParser {
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
private class GuardedMD5AnimParser extends MD5AnimParser {
    public function new() super(Vector3D.Y_AXIS, Math.PI / 2);
    override function proceedParsing():Bool {
        try return super.proceedParsing() catch (error:Dynamic) return SceneModelParser.failed(this, error);
    }
}
#end
