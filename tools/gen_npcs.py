# Génère Npcs.lua (position des marchands de recettes) et les noms localisés
# depuis QuestieDB (https://github.com/Questie/QuestieDB, GPL-3.0), données Forever.
# Usage : python3 tools/gen_npcs.py chemin/vers/QuestieDB Sources.lua .
# Nécessite : pip install lupa
import os, re, sys
from lupa import LuaRuntime
qdb, sources, out_dir = sys.argv[1], sys.argv[2], sys.argv[3]
lua = LuaRuntime(unpack_returned_tuples=True)

def load_return_block(path, marker):
    text = open(path, encoding='utf-8').read()
    start = text.index(marker)
    body = text[text.index('[[', start) + 2:text.index(']]', start)]
    return lua.execute(body)

# PNJ référencés par Sources.lua : {pnj, zone, faction, ...}
wanted = {}
for v in re.findall(r'v=\{([^}]*)\}', open(sources, encoding='utf-8').read()):
    vals = v.split(',')
    for i in range(0, len(vals), 3):
        wanted.setdefault(int(vals[i]), set()).add(int(vals[i + 1]))

npcs = load_return_block(os.path.join(qdb, 'data', 'Forever', 'foreverNpcDB.lua'), 'QuestieDB.npcData')
NAME, SPAWNS = 1, 7
rows, missing = [], 0
for npc, zones in sorted(wanted.items()):
    data = npcs[npc]
    if data is None:
        missing += 1
        continue
    spawns = data[SPAWNS]
    coords = []
    if spawns is not None:
        for zone in sorted(zones):
            pts = spawns[zone]
            if pts is not None and pts[1] is not None:
                coords.append('%d,%.1f,%.1f' % (zone, pts[1][1], pts[1][2]))
    name = (data[NAME] or '').replace('\\', '\\\\').replace('"', '\\"')
    rows.append('[%d]={"%s",%s},' % (npc, name, ','.join(coords)) if coords else '[%d]={"%s"},' % (npc, name))

with open(os.path.join(out_dir, 'Npcs.lua'), 'w', encoding='utf-8') as f:
    f.write('-- Généré par tools/gen_npcs.py, ne pas modifier à la main.\n')
    f.write('-- Source : QuestieDB (GPL-3.0), données Forever. https://github.com/Questie/QuestieDB\n')
    f.write('-- [pnj] = {nom anglais, zone, x, y, zone, x, y, ...} (coordonnées en % de la carte de la zone)\n')
    f.write('local _, ns = ...\nns.Npcs = {\n' + '\n'.join(rows) + '\n}\n')

ids = {npc for npc in wanted if npcs[npc] is not None}
for loc in ('frFR', 'deDE', 'esES', 'esMX'):
    path = os.path.join(qdb, 'l10n', 'Forever', 'lookupNpcs', loc + '.lua')
    names = load_return_block(path, 'npcNameLookup')
    lines = []
    for npc in sorted(ids):
        entry = names[npc]
        if entry is not None and entry[1]:
            lines.append('[%d]="%s",' % (npc, entry[1].replace('\\', '\\\\').replace('"', '\\"')))
    with open(os.path.join(out_dir, 'Locales', 'Npcs_%s.lua' % loc), 'w', encoding='utf-8') as f:
        f.write('-- Généré par tools/gen_npcs.py. Noms de PNJ localisés, source : QuestieDB (GPL-3.0).\n')
        f.write('if GetLocale() ~= "%s" then return end\nlocal _, ns = ...\nns.NpcNames = {\n' % loc)
        f.write('\n'.join(lines) + '\n}\n')
    print(loc, len(lines), 'noms')
print(len(rows), 'PNJ,', missing, 'absents de QuestieDB')
