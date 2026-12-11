"""Build the campus snapshot from the OpenStreetMap API bbox XML."""
import json
import sys
import xml.etree.ElementTree as ET
from collections import Counter
from pathlib import Path

root = ET.parse(sys.argv[1]).getroot()
nodes = {n.attrib['id']: [float(n.attrib['lon']), float(n.attrib['lat'])]
         for n in root.findall('node')}
ways = {w.attrib['id']: w for w in root.findall('way')}


def tags(item):
    return {t.attrib['k']: t.attrib['v'] for t in item.findall('tag')}


def coordinates(way):
    return [nodes[n.attrib['ref']] for n in way.findall('nd')]


boundary = coordinates(ways['421754739'])


def inside(point):
    x, y = point
    return sum((ay > y) != (by > y) and x < (bx - ax) * (y - ay) / (by - ay) + ax
               for (ax, ay), (bx, by) in zip(boundary, boundary[1:])) % 2 == 1


def feature(geometry_type, points, **properties):
    return {'type': 'Feature', 'properties': properties,
            'geometry': {'type': geometry_type, 'coordinates': points}}


features = [feature('Polygon', [boundary], kind='boundary')]
venues = []
for osm_id, way in ways.items():
    if osm_id == '421754739':
        continue
    points = coordinates(way)
    if len(points) < 2 or not any(map(inside, points)):
        continue
    t = tags(way)
    closed = len(points) >= 4 and points[0] == points[-1]
    if closed:
        kind = ('building' if 'building' in t else
                'water' if 'water' in t or t.get('natural') == 'water' else
                'sports' if t.get('leisure') in {'pitch', 'track'} else
                'green' if t.get('leisure') in {'park', 'garden'} or
                t.get('landuse') in {'grass', 'forest', 'recreation_ground'} or
                t.get('natural') in {'wood', 'grassland'} else
                'parking' if t.get('amenity') == 'parking' else None)
        if kind:
            features.append(feature('Polygon', [points], kind=kind))
        center = [sum(axis) / (len(points) - 1) for axis in zip(*points[:-1])]
        if t.get('name') and kind and inside(center):
            name = t['name']
            if t.get('building') == 'dormitory' and name.startswith('Block '):
                name = 'Hostel ' + name
            venues.append((f'way/{osm_id}', name, center))
    highway = t.get('highway')
    if highway:
        kind = 'walkway' if highway in {'footway', 'steps', 'path', 'pedestrian', 'cycleway'} else 'road'
        features.append(feature('LineString', points, kind=kind))

for n in root.findall('node'):
    p = nodes[n.attrib['id']]
    t = tags(n)
    if t.get('name') and (t.get('amenity') or t.get('entrance')) and inside(p):
        venues.append((f"node/{n.attrib['id']}", t['name'], p))

name_counts = Counter(name for _, name, _ in venues)
for osm_id, name, point in sorted(venues, key=lambda v: (v[1].casefold(), v[2][0])):
    if name_counts[name] > 1:
        same = sorted(p[0] for _, other, p in venues if other == name)
        name = f'{name} ({same.index(point[0]) + 1})'
    features.append(feature('Point', [round(x, 7) for x in point],
                            kind='venue', id=osm_id, name=name))

snapshot = {
    'type': 'FeatureCollection',
    'attribution': '© OpenStreetMap contributors',
    'license': 'https://opendatacommons.org/licenses/odbl/1-0/',
    'source': 'https://www.openstreetmap.org/way/421754739',
    'features': features,
}
Path(sys.argv[2]).write_text(json.dumps(snapshot, ensure_ascii=False,
                                       separators=(',', ':')) + '\n')
