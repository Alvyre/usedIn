# Génère Data.lua depuis SkillUp Forever (https://github.com/cjber/skillup-forever, GPL-3.0),
# fichiers Data/Recipes.lua et Data/Thresholds.lua, extraits des DB2 du client Forever.
# Usage : python3 gen_data.py chemin/vers/skillup-forever/Data ../Data.lua
import re, sys, os
data_dir, out = sys.argv[1], sys.argv[2]

def block(text, name):
    start = text.index('ns.%s = {' % name)
    return text[start:text.index('\n}', start)]

rec = block(open(os.path.join(data_dir, 'Recipes.lua'), encoding='utf-8').read(), 'RecipeData')
thr = block(open(os.path.join(data_dir, 'Thresholds.lua'), encoding='utf-8').read(), 'Thresholds')
header = open(os.path.join(data_dir, 'Recipes.lua'), encoding='utf-8').read().split('\n')[2]

thresholds = {int(m[1]): [int(x) for x in m[2].split(',')]
              for m in re.finditer(r'\[(\d+)\]\s*=\s*\{\s*([\d,\s]+?)\s*\}', thr)}

line_re = re.compile(r'^\s*\[(\d+)\]\s*=\s*\{(.*)\},?\s*$', re.M)
rows, no_thr = [], 0
for m in line_re.finditer(rec):
    spell, body = int(m[1]), m[2]
    prof = int(re.search(r'skillLine\s*=\s*(\d+)', body)[1])
    reag = re.findall(r'\{\s*itemID\s*=\s*(\d+)\s*,\s*quantity\s*=\s*(\d+)\s*\}', body.split('output')[0])
    out_m = re.search(r'output\s*=\s*\{\s*itemID\s*=\s*(\d+)', body)
    item = int(out_m[1]) if out_m else 0
    if not reag:
        continue
    t = thresholds.get(spell)
    if not t:
        no_thr += 1
        t = [0, 0, 0, 0]
    flat = ','.join('%s,%s' % r for r in reag)
    rows.append((prof, t[0], spell, '{%d,%d,%d,%d,{%s},%d,%d,%d},' % (prof, item, t[0], spell, flat, t[1], t[2], t[3])))
rows.sort()
with open(out, 'w', encoding='utf-8') as f:
    f.write('-- Généré par tools/gen_data.py, ne pas modifier à la main.\n')
    f.write('-- Format : {métier (skillLineID), objet créé (0 = aucun), niveau orange (requis), id de recette,\n')
    f.write('--           {composant, quantité, ...}, niveau jaune, niveau vert, niveau gris}\n')
    f.write('-- Source : SkillUp Forever (GPL-3.0), https://github.com/cjber/skillup-forever\n')
    f.write('-- %s\n' % header.lstrip('- '))
    f.write('local _, ns = ...\nns.StaticRecipes = {\n')
    f.write('\n'.join(r[3] for r in rows))
    f.write('\n}\n')
print(len(rows), 'recettes,', no_thr, 'sans seuils')
