package backend.codename;

/** Native CFFI primitives wrapped in Haxe closures so HScript can call them. */
class CodenameNdll
{
 public static final os:String=#if android 'android' #elseif windows 'windows' #elseif linux 'linux' #elseif mac 'mac' #else 'unsupported' #end;
 public static function getFunction(library:String,name:String,args:Int):Dynamic
 {
  if(args < -1 || args>25) throw 'NDLL argument count must be -1 or 0..25';
  var native:Dynamic=null;
  // Mods may declare optional desktop effects without ever calling them.
  // Resolve only on invocation; unavailable native code still raises an error.
  return Reflect.makeVarArgs(function(values:Array<Dynamic>) {
   if(args>=0 && values.length!=args) throw 'NDLL '+name+' expects '+args+' arguments';
   if(native==null) {
    var path=CodenameModAssets.find('ndlls/'+CodenameData.safePath(library)+'-'+os+'.ndll');
    if(path==null) path=CodenameModAssets.find('ndlls/'+CodenameData.safePath(library)+'.ndll');
    if(path==null) throw 'NDLL not found for '+os+': '+library;
    native=getFunctionFromPath(path,name,args);
   }
   return Reflect.callMethod(null,native,values);
  });
 }
 public static function getFunctionFromPath(path:String,name:String,args:Int):Dynamic
 {
  if(args < -1 || args>25) throw 'NDLL argument count must be -1 or 0..25';
  if(!CodenameModAssets.owns(path) || !FileSystem.exists(path)) throw 'NDLL path is outside the active mod: '+path;
  #if (cpp || neko)
  // Stock Lime/Neko append .ndll; Codename's modified Lime accepts full filenames.
  var nativePath=FileSystem.fullPath(path);
  if(haxe.io.Path.extension(nativePath).toLowerCase()=='ndll') nativePath=haxe.io.Path.withoutExtension(nativePath);
  var native=lime.system.CFFI.load(nativePath,name,args);
  if(native==null) throw 'NDLL primitive not found: '+name;
  return Reflect.makeVarArgs(function(values:Array<Dynamic>) {
   if(args>=0 && values.length!=args) throw 'NDLL '+name+' expects '+args+' arguments';
   return invoke(native,values);
  });
  #else
  throw 'NDLL is unavailable on this target';
  #end
 }
 static function invoke(native:Dynamic,values:Array<Dynamic>):Dynamic
 {
  // CFFI primitives lack reflection. Each case must make a direct Dynamic call.
  return switch(values.length)
  {
   case 0:native();
   case 1:native(values[0]);
   case 2:native(values[0],values[1]);
   default:invokeMany(native,values);
  };
 }
 static function invokeMany(native:Dynamic,values:Array<Dynamic>):Dynamic
 {
  return switch(values.length)
  {
   case 3:native(values[0],values[1],values[2]);
   case 4:native(values[0],values[1],values[2],values[3]);
   case 5:native(values[0],values[1],values[2],values[3],values[4]);
   case 6:native(values[0],values[1],values[2],values[3],values[4],values[5]);
   case 7:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6]);
   case 8:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7]);
   case 9:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8]);
   case 10:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9]);
   case 11:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10]);
   case 12:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11]);
   case 13:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12]);
   case 14:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13]);
   case 15:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14]);
   case 16:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15]);
   case 17:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16]);
   case 18:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17]);
   case 19:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18]);
   case 20:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19]);
   case 21:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19],values[20]);
   case 22:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19],values[20],values[21]);
   case 23:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19],values[20],values[21],values[22]);
   case 24:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19],values[20],values[21],values[22],values[23]);
   case 25:native(values[0],values[1],values[2],values[3],values[4],values[5],values[6],values[7],values[8],values[9],values[10],values[11],values[12],values[13],values[14],values[15],values[16],values[17],values[18],values[19],values[20],values[21],values[22],values[23],values[24]);
   default:throw 'NDLL calls support at most 25 arguments';
  };
 }
}
