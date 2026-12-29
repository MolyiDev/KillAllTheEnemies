"""Joins each great pool giant's .bbmodel files (a file a mesh) into one to look at in Blockbench: Assets/models/Bosses/whole/.
Only for looking and commenting: the game's models are built from the separate files.
    python3 tools/blockbench/whole_giants.py [v2]        # v2: the remade ones in each model/v2/, named "... new"."""
import base64, json, os, sys, uuid
R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'Assets', 'models', 'Bosses')
NEW = 'v2' in sys.argv[1:]
G, M, S = (f'{giant}/model' + ('/v2' if NEW else '') for giant in ('CoreGiant', 'MoltenGiant', 'ShatteredGiant'))
hand = lambda s, x: [(f'{S}/hand/{s}', p, (x, 60, -90), f'Hand {s}: ') for p in ('Body', 'Crystal')]
shattered = [(S, p, (0, 0, 0), '') for p in ('Body', 'Crystal', 'Eyes', 'Heart')]


def left_sign():
    d = json.load(open(f'{R}/{S}/Body.bbmodel')); by = {e['uuid']: e for e in d['elements']}; xs = []
    def walk(n, inside):
        if isinstance(n, str):
            e = by.get(n)
            if inside and e: xs.extend(v[0] + e['origin'][0] for v in e['vertices'].values())
            return
        for c in n['children']: walk(c, inside or n['name'].endswith('ArmL') or n['name'] == 'ShoulderL')
    for n in d['outliner']: walk(n, False)
    return 1 if sum(xs) > 0 else -1


side = left_sign()
hands = hand('left', 260 * side) + hand('right', -260 * side)
WHOLE = {
    '40 Crystal Giant': ([(G, p, (0, 0, 0), '') for p in ('Body', 'Crystal', 'Eyes', 'Heart')], ''),
    '60 Molten Giant': ([(M, p, (0, 0, 0), '') for p in ('Body', 'Melt', 'Crystal', 'Eyes', 'Heart', 'Lens')]
                        + ([] if NEW else [(f'{M}/prism', 'Prism', (330, 0, 0), 'Prism: ')]), ''),
    '80 Shattered Giant': (shattered + hands, ''),
    '100 The Core': ([(f'{S}/core', p, at, tag) for _, p, at, tag in shattered] + hands if NEW else shattered + hands, '_core'),
}


def png(path):
    return 'data:image/png;base64,' + base64.b64encode(open(path, 'rb').read()).decode()


os.makedirs(f'{R}/whole', exist_ok=True)
for name, (parts, heat) in WHOLE.items():
    name += ' new' if NEW else ''
    out = None
    for folder, mesh, (dx, dy, dz), tag in parts:
        d = json.load(open(f'{R}/{folder}/{mesh}.bbmodel'))
        if out is None:
            out = {k: d[k] for k in ('meta', 'resolution')}
            out.update(name=name, elements=[], outliner=[], textures=[])
        base, new = len(out['textures']), {}
        for t in d['textures']:
            t = dict(t, id=str(len(out['textures'])), uuid=str(uuid.uuid4()), name=tag + t['name'], path='', relative_path='')
            hot = '' if folder.endswith('/core') else f'{R}/{folder}/tex/{mesh}{heat}_color.png'
            if heat and os.path.exists(hot): t['source'] = png(hot)
            elif hot and heat: print('  no hot paint:', folder, mesh)
            out['textures'].append(t)
        for e in d['elements']:
            new[e['uuid']] = str(uuid.uuid4()); e['uuid'] = new[e['uuid']]
            e['origin'] = [a + b for a, b in zip(e['origin'], (dx, dy, dz))]
            for f in e['faces'].values():
                if f.get('texture') is not None: f['texture'] += base
            out['elements'].append(e)

        def shift(n):
            if isinstance(n, str): return new[n]
            n = dict(n, uuid=str(uuid.uuid4()), children=[shift(c) for c in n['children']])
            if 'origin' in n: n['origin'] = [a + b for a, b in zip(n['origin'], (dx, dy, dz))]
            return n
        out['outliner'].append({'name': tag + mesh, 'uuid': str(uuid.uuid4()), 'origin': [dx, dy, dz], 'isOpen': False, 'children': [shift(n) for n in d['outliner']]})
    json.dump(out, open(f'{R}/whole/{name}.bbmodel', 'w'))
    print(name, len(out['elements']), 'meshes', sum(len(e['faces']) for e in out['elements']), 'faces', len(out['textures']), 'textures')
print('left is', '+X' if side > 0 else '-X')
