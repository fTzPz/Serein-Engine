package shaders;

import flixel.addons.display.FlxRuntimeShader;
#if !lime_bgfx
import lime.graphics.opengl.GLProgram;
#end
import lime.app.Application;

@:access(openfl.display.Shader)
@:access(openfl.display3D.Program3D)
class ErrorHandledShader extends FlxShader implements IErrorHandler
{
	public static var brokenShaders:Map<String, Bool> = new Map<String, Bool>();
	public var shaderName:String = '';
	public var failureKey(get, never):String;
	function get_failureKey():String return sourceKey(shaderName, glFragmentSource, glVertexSource, Std.string(precisionHint));
	public var failed:Bool = false;
	public var lastError:Dynamic = null;
	public dynamic function onError(error:Dynamic):Void {}
	public function new(?shaderName:String)
	{
		this.shaderName = shaderName;
		super();
		#if (android || lime_bgfx)
		glFragmentSource = mobile.backend.MobileShader.source(glFragmentSource);
		glVertexSource = mobile.backend.MobileShader.source(glVertexSource);
		#end
	}

	override function __processGLData(source:String, storageType:String):Void
		super.__processGLData(backend.codename.CodenameShaderSource.reflectionSource(source), storageType);

	#if lime_bgfx
	// The fork owns source translation and backend bindings in Shader.__initGL.
	// Reflecting uniforms before a context exists is not a failed link.
	override function __initGL():Void
	{
		if (__context == null || __processOnly)
		{
			super.__initGL();
			return;
		}
		var key = failureKey;
		if (ErrorHandledShader.isBroken(key))
		{
			failed = true;
			lastError = 'This shader source already failed in this session.';
			return;
		}
		failed = false;
		lastError = null;
		try
		{
			super.__initGL();
			if (__context.isBGFX && (program == null || program.__shaderProgram == null))
				throw 'BGFX could not link ' + shaderName;
		}
		catch (error:Dynamic)
		{
			failed = true;
			lastError = error;
			program = null;
			ErrorHandledShader.crashSave(shaderName, error, onError, key);
		}
	}
	#else
	override function __createGLProgram(vertexSource:String, fragmentSource:String):GLProgram
	{
		var key = failureKey;
		if (isBroken(key))
		{
			failed = true;
			lastError = 'This shader source already failed in this session.';
			onError(lastError);
			return null;
		}
		failed = false;
		lastError = null;
		try
		{
			final res = super.__createGLProgram(mobile.backend.MobileShader.program(vertexSource, false),
				mobile.backend.MobileShader.program(fragmentSource, true));
			return res;
		}
		catch (error)
		{
			failed = true;
			lastError = error;
			ErrorHandledShader.crashSave(this.shaderName, error, onError, key);
			return null;
		}
	}
	#end

	/** Names are only labels: two mods may ship unrelated shaders called "bloom". */
	public static function sourceKey(shaderName:String, fragmentSource:String, vertexSource:String, ?precision:String):String
	{
		var profile = #if lime_bgfx 'bgfx' #elseif android 'android:' + Std.string(ClientPrefs.data.mobileShaderPrecision) #else 'desktop' #end;
		return (shaderName == null ? 'unnamed' : shaderName) + '@' + haxe.crypto.Sha256.encode(
			profile + ':' + precision + '\x00' + haxe.Json.stringify([fragmentSource, vertexSource]));
	}

	public static function isBroken(key:String):Bool
		return key != null && brokenShaders.exists(key) && brokenShaders.get(key);
	
	public static function crashSave(shaderName:String, error:Dynamic, onError:Dynamic, ?key:String) // prevent the app from dying immediately
	{
		if(shaderName == null) shaderName = 'unnamed';
		if (key != null) brokenShaders.set(key, true);
		var alertTitle:String = 'Error on Shader: "$shaderName"';

		trace(error);

		var message = 'Check the trace log for shader diagnostics.';
		#if (sys && !debug)
		try
		{
			// Shader names can contain folder separators. They must not become
			// nested log paths or make an error handler throw a second error.
			var safeName = ~/[^A-Za-z0-9._-]/g.replace(shaderName, '_').substr(0, 80);
			var dateNow = Date.now().toString().replace(' ', '_').replace(':', '-');
			if(!FileSystem.exists('./logs/')) FileSystem.createDirectory('./logs/');
			var crashLogPath = './logs/shader_${safeName}_${dateNow}.txt';
			File.saveContent(crashLogPath, Std.string(error));
			message = 'Error log saved at: $crashLogPath';
		}
		catch(logError:Dynamic) trace('Could not write shader log: $logError');
		#end
		try
		{
			if(Application.current != null && Application.current.window != null)
				Application.current.window.alert(message, alertTitle);
		}
		catch(alertError:Dynamic) trace('Could not display shader error: $alertError');
		if(onError != null) onError(error);
	}
}

@:access(openfl.display.Shader)
@:access(openfl.display3D.Program3D)
class ErrorHandledRuntimeShader extends FlxRuntimeShader implements IErrorHandler implements backend.RuntimeShaderCamera.RuntimeShaderCameraHost
{
	@:noCompletion public var cameraUniformState = new backend.RuntimeShaderCamera.RuntimeShaderCameraState();
	@:noCompletion public function getCameraUniformState():backend.RuntimeShaderCamera.RuntimeShaderCameraState
		return cameraUniformState;
	public var shaderName:String = '';
	public var failureKey(get, never):String;
	function get_failureKey():String
		return ErrorHandledShader.sourceKey(shaderName, glFragmentSource, glVertexSource, Std.string(precisionHint));
	public var failed:Bool = false;
	public var lastError:Dynamic = null;
	public dynamic function onError(error:Dynamic):Void {}
	public function new(?shaderName:String, ?fragmentSource:String, ?vertexSource:String)
	{
		this.shaderName = shaderName;
		super(mobile.backend.MobileShader.source(backend.codename.CodenameShaderSource.fragmentHelpers(fragmentSource)), mobile.backend.MobileShader.source(vertexSource));
		applyUniformDefaults(fragmentSource);
		applyUniformDefaults(vertexSource);
		refreshFailureState();
	}

	/** Literal source defaults become OpenFL parameter values on GLES, where
	 * uniform initializers are illegal. Psych and Codename use the same parser. */
	function applyUniformDefaults(source:String):Void
	{
		for (name => value in backend.codename.CodenameShaderSource.defaults(source))
		{
			var field:Dynamic = Reflect.field(data, name);
			if (field != null) field.value = value;
		}
	}

	override function __processGLData(source:String, storageType:String):Void
		super.__processGLData(backend.codename.CodenameShaderSource.reflectionSource(source), storageType);

	override function __updateGL():Void
	{
		backend.RuntimeShaderCamera.update(this);
		try super.__updateGL()
		catch (error:Dynamic)
		{
			backend.RuntimeShaderCamera.restore(this);
			throw error;
		}
		backend.RuntimeShaderCamera.restore(this);
	}

	override function __updateGLFromBuffer(buffer:openfl.display._internal.ShaderBuffer, bufferOffset:Int):Void
	{
		backend.RuntimeShaderCamera.updateBuffer(this, buffer);
		super.__updateGLFromBuffer(buffer, bufferOffset);
	}

	/** Source setters are also used by Codename after construction. */
	public function refreshFailureState():Void
	{
		failed = ErrorHandledShader.isBroken(failureKey);
		lastError = failed ? 'This shader source already failed in this session.' : null;
	}

	#if lime_bgfx
	// The fork owns source translation and backend bindings in Shader.__initGL.
	// Reflecting uniforms before a context exists is not a failed link.
	override function __initGL():Void
	{
		if (__context == null || __processOnly)
		{
			super.__initGL();
			return;
		}
		var key = failureKey;
		if (ErrorHandledShader.isBroken(key))
		{
			failed = true;
			lastError = 'This shader source already failed in this session.';
			return;
		}
		failed = false;
		lastError = null;
		try
		{
			super.__initGL();
			if (__context.isBGFX && (program == null || program.__shaderProgram == null))
				throw 'BGFX could not link ' + shaderName;
		}
		catch (error:Dynamic)
		{
			failed = true;
			lastError = error;
			program = null;
			ErrorHandledShader.crashSave(shaderName, error, onError, key);
		}
	}
	#else
	override function __createGLProgram(vertexSource:String, fragmentSource:String):GLProgram
	{
		var key = failureKey;
		refreshFailureState();
		if (failed)
		{
			onError(lastError);
			return null;
		}
		try
		{
			final res = super.__createGLProgram(mobile.backend.MobileShader.program(vertexSource, false),
				mobile.backend.MobileShader.program(fragmentSource, true));
			return res;
		}
		catch (error)
		{
			failed = true;
			lastError = error;
			ErrorHandledShader.crashSave(this.shaderName, error, onError, key);
			return null;
		}
	}
	#end
}

interface IErrorHandler
{
	public var shaderName:String;
	public dynamic function onError(error:Dynamic):Void;
}
