# Génère Sources.lua (« où apprendre la recette ») depuis WhatsTraining
# (https://github.com/fusionpit/WhatsTraining, licence MIT), dossier Crafting/Recipes/Camelot.
# Usage : python3 tools/gen_sources.py chemin/vers/WhatsTraining Sources.lua
import glob, os, re, sys
src_dir, out = sys.argv[1], sys.argv[2]
FACTION = {'Alliance': 'A', 'Horde': 'H'}

def balanced(text, start):
    # Renvoie le contenu entre l'accolade ouvrante à `start` et sa fermante.
    depth = 0
    for i in range(start, len(text)):
        if text[i] == '{': depth += 1
        elif text[i] == '}':
            depth -= 1
            if depth == 0: return text[start + 1:i]
    raise ValueError('accolades non équilibrées')

def field(body, name):
    m = re.search(r'\b%s\s*=\s*' % name, body)
    if not m: return None
    i = m.end()
    if body[i] == '{': return balanced(body, i)
    return re.match(r'[^,}]+', body[i:])[0].strip()

entries = []
for path in sorted(glob.glob(os.path.join(src_dir, 'Crafting', 'Recipes', 'Camelot', '*.lua'))):
    text = open(path, encoding='utf-8').read()
    for m in re.finditer(r'\{\s*spell\s*=', text):
        body = balanced(text, m.start())
        spell = int(field(body, 'spell'))
        sources = re.findall(r'"(\w+)"', field(body, 'source') or '')
        if not sources: continue
        parts = ['s="%s"' % ','.join(sources)]
        cost = field(body, 'cost')
        if cost: parts.append('c=%s' % cost)
        teach = field(body, 'teach')
        if teach: parts.append('t=%s' % teach)
        vendors = field(body, 'vendors')
        if vendors:
            seen, flat = set(), []
            for v in re.finditer(r'\{([^{}]*)\}', vendors):
                npc = re.search(r'npc\s*=\s*(\d+)', v[1])
                area = re.search(r'area\s*=\s*(\d+)', v[1])
                fac = re.search(r'faction\s*=\s*"(\w+)"', v[1])
                key = (int(npc[1]) if npc else 0, int(area[1]) if area else 0, FACTION.get(fac[1], '') if fac else '')
                if key[1] and key not in seen:
                    seen.add(key); flat.append('%d,%d,"%s"' % key)
            if flat: parts.append('v={%s}' % ','.join(flat))
        quests = field(body, 'quests')
        if quests:
            ids = []
            for q in re.finditer(r'id\s*=\s*(\d+)', quests):
                if q[1] not in ids: ids.append(q[1])
            if ids: parts.append('q={%s}' % ','.join(ids))
        rep = field(body, 'reputation')
        if rep:
            nums = re.findall(r'(\d+)\s*,\s*(\d+)\s*,\s*ns\.L', rep)
            if nums: parts.append('r={%s}' % ','.join('%s,%s' % n for n in nums))
        entries.append((spell, '[%d]={%s},' % (spell, ','.join(parts))))
entries.sort()
with open(out, 'w', encoding='utf-8') as f:
    f.write('-- Généré par tools/gen_sources.py, ne pas modifier à la main.\n')
    f.write('-- Source : WhatsTraining (licence MIT, Copyright (c) 2019), https://github.com/fusionpit/WhatsTraining\n')
    f.write('-- s = sources (trainer, vendor, drop, quest...), c = coût en cuivre, t = objet qui apprend la recette,\n')
    f.write('-- v = {pnj, zone, faction, ...} des vendeurs, q = quêtes, r = {faction, réputation requise, ...}\n')
    f.write('local _, ns = ...\nns.RecipeSources = {\n')
    f.write('\n'.join(e[1] for e in entries))
    f.write('\n}\n')
print(len(entries), 'recettes avec source')
