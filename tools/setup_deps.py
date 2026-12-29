#!/usr/bin/env python3
"""Restore the exact Haxe dependencies recorded in dependency-lock.json."""
import argparse,concurrent.futures,hashlib,json,shutil,subprocess,tempfile,urllib.request,zipfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
LIBS=ROOT/'.haxelib'
LOCK=json.loads((ROOT/'tools/dependency-lock.json').read_text())

def choose_profile(name, base, preview):
    if name == 'standard':
        return dict(base)
    if name != 'preview5':
        raise ValueError('Unknown dependency profile')
    overlays = preview['overrides']
    if set(overlays) != {'openfl', 'lime', 'funkin.vis'}:
        raise ValueError('Incomplete Preview 5 backend set')
    if 'native_url' in overlays['lime'] or not overlays['lime'].get('submodules'):
        raise ValueError('Preview 5 needs its own native Lime sources')
    return {**base, **overlays}


def reserve_profile(libraries, name):
    """Do not switch the ABI of an existing local Haxelib installation."""
    marker = libraries / '.serein-profile'
    libraries.mkdir(parents=True, exist_ok=True)
    if not marker.exists():
        if name != 'standard' and any(libraries.iterdir()):
            raise ValueError('Use a separate clean checkout for Preview 5')
        try:
            with marker.open('x') as out:
                out.write(name + '\n')
        except FileExistsError:
            pass
    if marker.read_text().strip() != name:
        raise ValueError('This checkout uses a different Haxelib profile. Use a separate checkout.')


def restore_lime_native(target, cache=None, spec=None):
    """Use only the hashed ndll payload. Leave the fork's Gradle templates untouched."""
    spec = LOCK['lime'] if spec is None else spec
    target = Path(target).resolve()
    if not (target / 'haxelib.json').is_file():
        raise ValueError('Missing Lime source tree: '+str(target))
    with tempfile.TemporaryDirectory(prefix='serein-lime-') as tmp:
        package = Path(cache) if cache else Path(tmp)/'lime.zip'
        def verified(path):
            if not path.is_file():
                return False
            digest = hashlib.sha256()
            with path.open('rb') as stream:
                for chunk in iter(lambda: stream.read(1024*1024), b''):
                    digest.update(chunk)
            return digest.hexdigest() == spec['native_sha256']

        if not verified(package):
            partial = Path(tmp)/'download.zip'
            urllib.request.urlretrieve(spec['native_url'],partial)
            if not verified(partial):
                raise RuntimeError('Lime archive checksum mismatch')
            package.parent.mkdir(parents=True,exist_ok=True)
            shutil.copyfile(partial,package)
        found = 0
        with zipfile.ZipFile(package) as archive:
            for entry in archive.infolist():
                relative = entry.filename.removeprefix('lime-haxelib/')
                if not relative.startswith('ndll/') or entry.is_dir():
                    continue
                out = (target / relative).resolve()
                if ('..' in Path(relative).parts or '\\' in relative or ':' in relative
                        or not out.is_relative_to(target / 'ndll')):
                    raise RuntimeError('Unsafe Lime archive entry: ' + entry.filename)
                out.parent.mkdir(parents=True,exist_ok=True)
                with archive.open(entry) as src, out.open('wb') as dst:
                    shutil.copyfileobj(src,dst)
                found += 1
        if not found:
            raise RuntimeError('Empty Lime native library payload')
        return found


def install(name):
    spec=LOCK[name];base=LIBS/name.replace('.',',');target=base/'pinned'
    config=target/spec['source_subdir']/'haxelib.json'
    if not config.is_file():
        target.mkdir(parents=True,exist_ok=True)
        if not (target/'.git').exists():
            subprocess.run(['git','init','-q',str(target)],check=True)
            subprocess.run(['git','remote','add','origin',spec['url']],cwd=target,check=True)
        subprocess.run(['git','fetch','--depth','1','origin',spec['commit']],cwd=target,check=True)
        subprocess.run(['git','checkout','--detach',spec['commit']],cwd=target,check=True)
    metadata=json.loads(config.read_text(encoding='utf-8-sig'))
    revision=subprocess.check_output(['git','rev-parse','HEAD'],cwd=target,text=True).strip()
    if revision!=spec['commit']:
        raise RuntimeError('Dependency commit mismatch: '+name+' ('+revision+')')
    for patch in spec.get('patches',[]):
        patched_file=target/patch['file']
        digest=hashlib.sha256(patched_file.read_bytes()).hexdigest()
        if digest==patch['before_sha256']:
            subprocess.run(['git','apply','--check',str(ROOT/patch['path'])],cwd=target,check=True)
            subprocess.run(['git','apply',str(ROOT/patch['path'])],cwd=target,check=True)
        elif digest!=patch['after_sha256']:
            raise RuntimeError('Unexpected source before dependency patch: '+name+'/'+patch['file'])
        if hashlib.sha256(patched_file.read_bytes()).hexdigest()!=patch['after_sha256']:
            raise RuntimeError('Dependency patch verification failed: '+name)
    if metadata['name']!=name or metadata['version']!=spec['version']:
        raise RuntimeError('Dependency version mismatch: '+name)
    if spec.get('submodules'):
        # Git uses the exact gitlinks, including nested native dependencies.
        subprocess.run(['git','submodule','update','--init','--recursive','--depth','1'],cwd=target,check=True)
        for directory, expected in spec['submodules'].items():
            actual=subprocess.check_output(['git','rev-parse','HEAD'],cwd=target/directory,text=True).strip()
            if actual != expected:
                raise RuntimeError('Submodule revision mismatch: '+directory)
    if name=='hxdiscord_rpc' and not (target/'project/rapidjson/include/rapidjson/document.h').is_file():
        # The headers are a Git submodule pinned by the hxdiscord_rpc commit.
        # A normal shallow checkout does not materialize them automatically.
        subprocess.run(['git','submodule','update','--init','--depth','1','project/rapidjson'],cwd=target,check=True)
    (base/'.dev').write_text(str(config.parent.resolve()))
    if name=='lime' and 'native_url' in spec and not (target/'ndll/Linux64/lime.ndll').is_file():
        restore_lime_native(target)
    return name+': '+spec['version']+' / '+spec['commit']

if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('libraries',nargs='*',help='Optional names from dependency-lock.json; default restores all')
    parser.add_argument('--profile', choices=('standard','preview5'), default='standard',
                        help='Preview 5 restores the source forks in a separate clean checkout')
    parser.add_argument('--workers',type=int,default=4)
    parser.add_argument('--lime-native', type=Path, help='Restore native libraries to an existing pinned Lime checkout only')
    parser.add_argument('--archive-cache',type=Path, help='Local cache path of the verified Lime ZIP')
    args=parser.parse_args()
    profile=json.loads((ROOT/'tools/preview5-backends.lock.json').read_text())
    if args.profile=='preview5':
        if args.lime_native is not None or args.libraries:
            parser.error('Preview 5 must restore the whole profile without a stock native archive')
        if profile['sourceCommit'] != json.loads((ROOT/'tools/preview5-assets.lock.json').read_text())['sourceCommit']:
            parser.error('Backend pins do not match the Preview 5 reference')
    LOCK=choose_profile(args.profile,LOCK,profile)
    if args.lime_native is not None:
        marker=LIBS/'.serein-profile'
        if marker.is_file() and marker.read_text().strip() != 'standard':
            parser.error('Stock native Lime files cannot be installed in the Preview 5 checkout')
        if args.libraries:
            parser.error('--lime-native cannot be combined with a library list')
        print('Verified Lime native files:',restore_lime_native(args.lime_native,args.archive_cache))
        raise SystemExit(0)
    names=args.libraries or list(LOCK)
    unknown=set(names)-set(LOCK)
    if unknown:parser.error('Unknown dependencies: '+', '.join(sorted(unknown)))
    reserve_profile(LIBS, args.profile)
    with concurrent.futures.ThreadPoolExecutor(max_workers=max(1,args.workers)) as pool:
        for result in pool.map(install,names):print(result,flush=True)
    if args.profile=='preview5':
        print('Preview 5 sources restored. Native Lime binaries for this fork are still required.')
