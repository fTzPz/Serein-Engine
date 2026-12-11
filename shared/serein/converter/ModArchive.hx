package serein.converter;

import haxe.io.Bytes;
import haxe.io.Path;
import haxe.crypto.Crc32;
import sys.FileSystem;
import sys.io.File;
using StringTools;

typedef ModOutput = {var path:String; var source:Null<String>; var text:Null<String>;}

/** ZIP input is inspected through its central directory before allocating file data.
 * Output stores one file at a time, so audio and textures do not accumulate in RAM.
 */
class ModArchive {
    public static function isImportId(id:String):Bool {
        return id != null && ~/^serein-import-[a-f0-9]{12}$/.match(id);
    }

    public static function createImportId():String {
        var seed = Date.now().getTime() + ':' + Std.random(0x3fffffff) + ':' + Std.random(0x3fffffff);
        return 'serein-import-' + haxe.crypto.Md5.encode(seed).substr(0, 12);
    }

    /** Publish only after all converted files have been written. */
    public static function install(installRoot:String, id:String, files:Array<ModOutput>):Void {
        if (!isImportId(id)) throw 'Invalid import identifier.';
        if (files.length > 20000) throw 'Too many output files.';
        FileSystem.createDirectory(installRoot);
        var root = Path.removeTrailingSlashes(FileSystem.fullPath(installRoot));
        var destination = Path.join([root, id]);
        if (FileSystem.exists(destination)) throw 'This import is already installed. Analyze the source again to install another copy.';
        var staging = Path.join([Path.directory(root), '.' + createImportId()]);
        if (FileSystem.exists(staging)) throw 'Import staging folder already exists. Retry the install.';
        FileSystem.createDirectory(staging);
        try {
            var seen = new Map<String, Bool>();
            for (file in files) {
                var name = safe(file.path);
                var key = name.toLowerCase();
                if (seen.exists(key)) throw 'Output path collision: ' + name;
                for (part in name.split('/')) {
                    if (~/[<>|"?*\x00-\x1f]/.match(part)
                        || part.endsWith('.') || part.endsWith(' ')
                        || ~/^(con|prn|aux|nul|com[0-9]|lpt[0-9])(?:\.|$)/i.match(part))
                        throw 'Output path is not portable: ' + name;
                }
                seen.set(key, true);
                var target = Path.join([staging, name]);
                FileSystem.createDirectory(Path.directory(target));
                if (file.text != null) File.saveContent(target, file.text);
                else copyResource(file.source, target);
            }
            if (!seen.exists('pack.json') || !seen.exists('weeks/weeklist.txt'))
                throw 'The import is missing its package or week list.';
            if (FileSystem.exists(destination)) throw 'This import is already installed.';
            FileSystem.rename(staging, destination);
        } catch (error:Dynamic) {
            try removeStagingDirectory(staging) catch (_:Dynamic) {}
            throw error;
        }
    }

    static function copyResource(source:String, target:String):Void {
        var input = File.read(source, true);
        try {
            var output = File.write(target, true);
            try output.writeInput(input) catch (error:Dynamic) {
                output.close();
                throw error;
            }
            output.close();
        } catch (error:Dynamic) {
            input.close();
            throw error;
        }
        input.close();
    }

    static function removeStagingDirectory(folder:String):Void {
        for (name in FileSystem.readDirectory(folder)) {
            var path = Path.join([folder, name]);
            if (FileSystem.isDirectory(path)) removeStagingDirectory(path);
            else FileSystem.deleteFile(path);
        }
        FileSystem.deleteDirectory(folder);
    }

    public static function safe(path:String):String {
        path=path.replace('\\','/');
        if(path=='' || path.startsWith('/') || path.indexOf(':')>=0 || ~/\x00/.match(path))throw 'Unsafe archive path: '+path;
        for(p in path.split('/'))if(p==''||p=='.'||p=='..')throw 'Unsafe archive path: '+path;
        return path;
    }
    public static function files(root:String):Array<String> {
        root=Path.normalize(FileSystem.fullPath(root));var out:Array<String>=[];var seen=new Map<String,Bool>();
        function visit(rel:String,depth:Int):Void {
            if(depth>40)throw 'Folder nesting exceeds 40 levels.';
            var path=rel==''?root:Path.join([root,rel]);
            var full=Path.normalize(FileSystem.fullPath(path));
            if(full!=root && !full.startsWith(root+'/'))throw 'A link points outside the selected folder: '+rel;
            if(seen.exists(full))throw 'Folder contains a repeated link: '+rel;
            seen.set(full,true);
            if(FileSystem.isDirectory(path)) {
                var children=FileSystem.readDirectory(path);children.sort(Reflect.compare);
                for(name in children)visit(rel==''?safe(name):safe(rel+'/'+name),depth+1);
            } else {out.push(rel);if(out.length>20000)throw 'Mod exceeds 20,000 files.';}
        }
        visit('',0);return out;
    }
    public static function extract(zip:String,destination:String,installationAssetsOnly:Bool = false):Void {
        if(FileSystem.exists(destination))throw 'ZIP extraction needs a new folder.';
        var input=File.read(zip,true),length=FileSystem.stat(zip).size;
        try {
            var tailLength=Std.int(Math.min(length,65557));input.seek(length-tailLength,SeekBegin);
            var tail=input.read(tailLength),end=-1;
            for(index in 0...tail.length-21) {
                var i=tail.length-22-index;
                if(tail.getInt32(i)==0x06054b50 && i+22+tail.getUInt16(i+20)==tail.length){end=i;break;}
            }
            if(end<0)throw 'ZIP central directory is missing.';
            var count=tail.getUInt16(end+10),start=tail.getInt32(end+16);
            if(tail.getUInt16(end+4)!=0 || tail.getUInt16(end+6)!=0 || tail.getUInt16(end+8)!=count || count==65535 || start<0)
                throw 'Multi-disk and ZIP64 archives are not supported; select an extracted folder.';
            if(count>20000)throw 'Archive exceeds 20,000 entries.';
            var entries:Array<Dynamic>=[],seen=new Map<String,Bool>();
            input.seek(start,SeekBegin);
            for(i in 0...count) {
                if(input.readInt32()!=0x02014b50)throw 'Invalid ZIP central directory.';
                var head=input.read(42),flags=head.getUInt16(4),method=head.getUInt16(6);
                var compressed=head.getInt32(16),size=head.getInt32(20),nameLength=head.getUInt16(24),extra=head.getUInt16(26),comment=head.getUInt16(28);
                var attributes=head.getInt32(34),offset=head.getInt32(38),name=input.readString(nameLength);
                input.seek(extra+comment,SeekCur);
                if((flags&1)!=0 || (method!=0&&method!=8))throw 'Encrypted or unsupported ZIP compression.';
                if(compressed<0 || size<0 || offset<0 || offset>=length)throw 'Invalid ZIP entry.';
                if(((attributes>>>16)&0xF000)==0xA000)throw 'ZIP symbolic links are not supported.';
                var directory=name.endsWith('/');if(directory)name=name.substr(0,name.length-1);
                name=safe(name);var key=name.toLowerCase();
                if(seen.exists(key))throw 'Duplicate ZIP path: '+name;seen.set(key,true);
                entries.push({name:name,directory:directory,offset:offset,size:size,compressed:compressed,method:method,crc:head.getInt32(12)});
            }
            if (installationAssetsOnly) {
                var names:Array<String> = [for (entry in entries) if (!entry.directory) entry.name];
                var layout = VSliceInstallationLayout.index(names);
                if (layout != null) {
                    var selected = [for (path in layout.paths) path => true];
                    entries = entries.filter(entry -> selected.exists(entry.name));
                }
            }
            var total:Float = 0;
            for (entry in entries) {
                if (entry.size > 128 * 1024 * 1024)
                    throw 'A selected ZIP entry exceeds 128 MiB.';
                total += entry.size;
                if (total > 1536 * 1024 * 1024) throw 'Expanded archive exceeds 1.5 GiB; select a folder instead.';
            }
            FileSystem.createDirectory(destination);
            for(e in entries) {
                var path=Path.join([destination,e.name]);
                if(e.directory){FileSystem.createDirectory(path);continue;}
                input.seek(e.offset,SeekBegin);
                var local=new haxe.zip.Reader(input).readEntryHeader();
                if(local==null || local.fileName!=e.name)throw 'ZIP local header does not match its directory.';
                var compressed:Bytes=input.read(e.compressed),data:Bytes;
                if(e.method==0)data=compressed;
                else data=haxe.zip.Reader.unzip({fileName:e.name,fileTime:Date.now(),fileSize:e.size,dataSize:e.compressed,
                    compressed:true,crc32:e.crc,data:compressed});
                if(data.length!=e.size || Crc32.make(data)!=e.crc)throw 'ZIP checksum mismatch: '+e.name;
                FileSystem.createDirectory(Path.directory(path));File.saveBytes(path,data);
            }
            input.close();
        } catch(e:Dynamic){input.close();throw e;}
    }
    public static function writeZip(destination:String,files:Array<ModOutput>):Void {
        if(FileSystem.exists(destination))throw 'Export refuses to overwrite an existing file.';
        if(files.length>20000)throw 'Too many output files.';
        var out=File.write(destination,true),central:Array<Dynamic>=[],seen=new Map<String,Bool>(),buffer=Bytes.alloc(65536);
        try {
            for(f in files) {
                var name=safe(f.path),key=name.toLowerCase();if(seen.exists(key))throw 'Output path collision: '+name;seen.set(key,true);
                var bytes=f.text==null?null:Bytes.ofString(f.text),size=bytes==null?FileSystem.stat(f.source).size:bytes.length;
                var crc=new Crc32();
                if(bytes!=null)crc.update(bytes,0,bytes.length);
                else {
                    var input=File.read(f.source,true);
                    try {while(true){var n=input.readBytes(buffer,0,buffer.length);if(n==0)break;crc.update(buffer,0,n);}}
                    catch(e:haxe.io.Eof){} catch(e:Dynamic){input.close();throw e;}input.close();
                }
                if(size<0 || out.tell()+size>2000000000)throw 'Export exceeds the 2 GB ZIP limit.';
                var encoded=Bytes.ofString(name),offset=out.tell(),checksum=crc.get();
                out.writeInt32(0x04034b50);out.writeUInt16(20);out.writeUInt16(0x800);out.writeUInt16(0);
                out.writeUInt16(0);out.writeUInt16(33);out.writeInt32(checksum);out.writeInt32(size);out.writeInt32(size);
                out.writeUInt16(encoded.length);out.writeUInt16(0);out.write(encoded);
                if(bytes!=null)out.write(bytes);
                else {var input=File.read(f.source,true);try out.writeInput(input) catch(e:Dynamic){input.close();throw e;}input.close();}
                central.push({name:encoded,size:size,crc:checksum,offset:offset});
            }
            var start=out.tell();
            for(e in central) {
                out.writeInt32(0x02014b50);out.writeUInt16(20);out.writeUInt16(20);out.writeUInt16(0x800);out.writeUInt16(0);
                out.writeUInt16(0);out.writeUInt16(33);out.writeInt32(e.crc);out.writeInt32(e.size);out.writeInt32(e.size);
                out.writeUInt16(e.name.length);out.writeUInt16(0);out.writeUInt16(0);out.writeUInt16(0);out.writeUInt16(0);
                out.writeInt32(0);out.writeInt32(e.offset);out.write(e.name);
            }
            var size=out.tell()-start;out.writeInt32(0x06054b50);out.writeUInt16(0);out.writeUInt16(0);
            out.writeUInt16(central.length);out.writeUInt16(central.length);out.writeInt32(size);out.writeInt32(start);out.writeUInt16(0);
            out.close();
        } catch(e:Dynamic){out.close();if(FileSystem.exists(destination))FileSystem.deleteFile(destination);throw e;}
    }
}
