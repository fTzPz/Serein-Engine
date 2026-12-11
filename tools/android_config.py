"""Read Android application/configuration values from the source project."""
import json
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]


def app_config():
    project = ET.parse(ROOT / 'Project.xml').getroot()
    result = {}
    for app in project.findall('app'):
        if app.get('if') not in (None, 'android') or app.get('unless') == 'android':
            continue
        result.update({key: value for key, value in app.attrib.items() if key not in ('if', 'unless')})
    result['build_number'] = int(project.find('meta').attrib['build-number'])
    return result


def android_config():
    lock = json.loads((ROOT / 'tools/android-build-lock.json').read_text())
    settings = ET.parse(ROOT / 'source/mobile/include_android.xml').getroot().find('config').attrib
    for name, attribute in [('minimum_sdk', 'minimum-sdk-version'), ('target_sdk', 'target-sdk-version'),
                            ('build_tools', 'build-tools-version'), ('gradle', 'gradle-version'), ('agp', 'gradle-plugin')]:
        if str(lock[name]) != settings[attribute]:
            raise RuntimeError('Android lock/config mismatch: ' + name)
    return lock
