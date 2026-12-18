#!/usr/bin/env python3
"""Assemble the real Plus AndroidX/Kotlin app around one or both freshly compiled ABIs."""
from pathlib import Path
import argparse,os,shutil,subprocess,zipfile,urllib.parse
from android_config import app_config,add_abi,selected_abis
ROOT=Path(__file__).resolve().parents[1]
def run(*args):subprocess.run([str(a) for a in args],check=True)
def main():
 parser=argparse.ArgumentParser(description=__doc__)
 parser.add_argument('--variant',choices=['debug','release'],default='debug',help='Release requires an explicit Serein signing key; debug uses the local SDK debug key')
 parser.add_argument('--output',type=Path)
 add_abi(parser)
 args=parser.parse_args()
 abis=selected_abis(args.abi)
 if args.output is None:args.output=ROOT/('export/SereinEngine-'+app_config()['version']+'-android-'+args.variant+('-'+args.abi if args.abi else '')+'.apk')
 if args.variant=='release':
  missing=[key for key in ['SEREIN_KEYSTORE','SEREIN_KEY_ALIAS','SEREIN_KEYSTORE_PASSWORD','SEREIN_KEY_PASSWORD'] if not os.environ.get(key)]
  if missing:parser.error('Release signing requires environment variables: '+', '.join(missing))
 project=ROOT/'export/release/android/bin'
 for abi in abis:
  if not (project/'app/src/main/jniLibs'/abi/'libApplicationMain.so').is_file():raise RuntimeError('Native ABI not compiled and staged: '+abi)
 run('python3',ROOT/'tools/stage_current_assets.py',project/'app/src/main/assets','android')
 run('python3',ROOT/'tools/stage_codename_resources.py',project/'app/src/main/assets')
 for script in ['prepare_android_project.py','stage_android_icon.py']:
  run('python3',ROOT/'tools'/script)
 command=os.environ.get('SEREIN_GRADLE') or os.environ.get('JSLICE_GRADLE') or shutil.which('gradle')
 if command:gradle=[command]
 else:gradle=['cmd','/c',str(project/'gradlew.bat')] if os.name=='nt' else ['bash',str(project/'gradlew')]
 proxy=urllib.parse.urlsplit(os.environ.get('HTTPS_PROXY') or os.environ.get('https_proxy') or '')
 proxy_flags=[]
 if proxy.hostname:
  for scheme in ['http','https']:proxy_flags.extend([f'-D{scheme}.proxyHost={proxy.hostname}',f'-D{scheme}.proxyPort={proxy.port or 80}'])
  proxy_flags.append('-Dhttp.nonProxyHosts=localhost|127.*')
 if args.abi:gradle.append('-PsereinAbi='+args.abi)
 subprocess.run(gradle+proxy_flags+['--no-daemon','--console=plain','--max-workers=2',':app:assemble'+args.variant.title()],cwd=project,check=True)
 built=project/('app/build/outputs/apk/'+args.variant+'/app-'+args.variant+'.apk')
 sdk=Path(os.environ['ANDROID_SDK_ROOT']);tools=sdk/'build-tools/36.0.0';java=Path(os.environ['JAVA_HOME'])/'bin/java'
 run(java,'-jar',tools/'lib/apksigner.jar','verify','--verbose','--print-certs',built)
 run(tools/'zipalign','-c','-P','16','4',built)
 with zipfile.ZipFile(built) as z:
  bad=z.testzip()
  if bad:raise RuntimeError('Corrupt APK member: '+bad)
  if {p.split('/')[1] for p in z.namelist() if p.startswith('lib/') and p.endswith('.so')} != set(abis):
   raise RuntimeError('Unexpected packaged ABI set')
  for abi in abis:
   if 'lib/'+abi+'/libApplicationMain.so' not in z.namelist():raise RuntimeError('Missing APK ABI: '+abi)
 args.output.parent.mkdir(parents=True,exist_ok=True);temporary=args.output.with_suffix('.partial');shutil.copyfile(built,temporary);os.replace(temporary,args.output)
 print('APK ready:',args.output,args.output.stat().st_size)
if __name__=='__main__':main()
