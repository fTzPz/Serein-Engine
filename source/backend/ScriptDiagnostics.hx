package backend;

typedef ScriptPosition = {
	> haxe.PosInfos,
	var ?funcName:String;
	var ?showLine:Null<Bool>;
	var ?isLua:Null<Bool>;
}

/** Logging must not turn a handled script error into an unrelated null crash. */
class ScriptDiagnostics
{
	public static function position(value:Dynamic):ScriptPosition
	{
		var result:ScriptPosition = {
			fileName: '<script>', lineNumber: 0, className: '', methodName: '', showLine: false
		};
		if (value == null) return result;
		for (field in ['fileName', 'lineNumber', 'className', 'methodName', 'funcName', 'customParams', 'isLua', 'showLine'])
			if (Reflect.hasField(value, field) && Reflect.field(value, field) != null)
				Reflect.setField(result, field, Reflect.field(value, field));
		if (Reflect.field(value, 'showLine') == null) result.showLine = result.lineNumber > 0;
		if (result.isLua == true) result.showLine = false;
		return result;
	}

	public static function message(text:Dynamic, value:ScriptPosition):String
	{
		var result = (value.funcName != null ? '(' + value.funcName + ') - ' : '') + value.fileName + ':';
		if (value.isLua == true) result += 'HScript:';
		if (value.showLine == true) result += value.lineNumber + ':';
		return result + ' ' + Std.string(text);
	}
}
