"""Read desktop application identity directly from Project.xml."""
from pathlib import Path
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]


def app_config():
    project = ET.parse(ROOT / 'Project.xml').getroot()
    result = {}
    for app in project.findall('app'):
        if app.get('if') not in (None, 'windows', 'desktop') or app.get('unless') in ('windows', 'desktop'):
            continue
        result.update({key: value for key, value in app.attrib.items() if key not in ('if', 'unless')})
    result['build_number'] = int(project.find('meta').attrib['build-number'])
    version = result['version'].split('.')
    if len(version) != 3 or not all(part.isdigit() for part in version):
        raise ValueError('Windows numeric version must have three numeric components: ' + result['version'])
    result['numeric_version'] = [int(part) for part in version] + [result['build_number']]
    if any(part < 0 or part > 65535 for part in result['numeric_version']):
        raise ValueError('Windows VERSIONINFO components must be in the range 0..65535')
    result['icon'] = 'art/serein/icon.ico'
    return result
