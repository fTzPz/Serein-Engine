package backend;

import sys.FileSystem;
using StringTools;

/** Exact filenames win. A unique case-insensitive match supports Windows mods on Android. */
class AssetFile
{
 public static function find(root:String, key:String):String
 {
  if (root == null || key == null || !FileSystem.exists(root) || !FileSystem.isDirectory(root)) return null;
  key = key.replace('\\', '/');
  if (key.startsWith('/') || key.indexOf(':') >= 0) return null;
  var parts = key.split('/').filter(part -> part != '' && part != '.');
  if (parts.contains('..')) return null;
  var direct = root + '/' + parts.join('/');
  if (FileSystem.exists(direct)) return direct;
  var current = root;
  for (part in parts)
  {
   if (!FileSystem.isDirectory(current)) return null;
   var exact = current + '/' + part;
   if (FileSystem.exists(exact)) {current = exact; continue;}
   var match:String = null;
   for (name in FileSystem.readDirectory(current))
    if (name.toLowerCase() == part.toLowerCase())
    {
     if (match != null) return null; // Ambiguous Linux/Android filenames must not depend on directory order.
     match = name;
    }
   if (match == null) return null;
   current += '/' + match;
  }
  return FileSystem.exists(current) ? current : null;
 }
}
