# UsedIn

Addon pour **World of Warcraft: Forever**. Il indique dans quelles recettes d'artisanat un composant est utilisé.

## Fonctions

- **Infobulle** : survolez un objet, la section « Utilisé dans » liste les recettes, le métier et le niveau requis.
- **`/usedin`** ouvre la fenêtre de recherche :
  - tapez un nom d'objet (ou une partie) ;
  - ou cliquez dans le champ puis Maj+clic sur un objet de vos sacs pour coller son lien ;
  - ou glissez un objet dans la case à gauche.
- **`/usedin Lin`** ouvre la fenêtre et cherche directement « Lin ».
- **`/usedin options`** ouvre les paramètres (aussi dans Échap > Options > AddOns > UsedIn).

## Paramètres

| Option | Effet |
|---|---|
| Afficher les recettes dans l'infobulle | Active ou coupe la section dans l'infobulle |
| Seulement mes métiers | Masque les recettes des métiers que le personnage n'a pas |
| Seulement les recettes apprises | Masque les recettes non apprises |
| Inclure tous mes personnages | Les deux filtres précédents valent pour tous les personnages du compte |
| Recettes affichées dans l'infobulle | Nombre de lignes avant « ... et N autres » |

Pour que « recettes apprises » fonctionne, ouvrez une fois la fenêtre de chaque métier sur chaque personnage. UsedIn y lit la liste des recettes apprises et l'enregistre.

## Données

- `Data.lua` contient les 2 509 recettes du client Forever (build 1.60.1.71139), nouveautés de Forever, enchantements et poisons compris. Elles viennent de [SkillUp Forever](https://github.com/cjber/skillup-forever) (licence GPL-3.0), qui les extrait des fichiers du jeu.
- Le niveau de chaque recette prend la couleur de difficulté du jeu (rouge, orange, jaune, vert, gris) selon la compétence du personnage.
- Si une recette manque, UsedIn l'ajoute quand vous ouvrez la fenêtre du métier concerné.
- En donjon, Forever masque certaines données d'infobulle aux addons. La section « Utilisé dans » peut alors ne pas s'afficher ; `/usedin` fonctionne toujours.

Pour mettre à jour les données : `python3 tools/gen_data.py <dossier Data de skillup-forever> Data.lua`.

## Installation

1. Fermez le jeu.
2. Copiez le dossier `UsedIn` (celui qui contient `UsedIn.toc`) dans le dossier AddOns de Forever. Le dossier doit s'appeler exactement `UsedIn`, comme le fichier `.toc` : si vous téléchargez le dépôt GitHub, renommez `usedIn` ou `usedIn-main` en `UsedIn`.
   - Windows : `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
   - macOS : `/Applications/World of Warcraft/_forever_/Interface/AddOns/`

   Le nom exact du sous-dossier (`_forever_`) peut varier : c'est celui qui contient `Wow.exe` ou `World of Warcraft.app` pour Forever. Créez `Interface` et `AddOns` s'ils n'existent pas.
3. Lancez le jeu. Sur l'écran de sélection du personnage, cliquez sur **AddOns** et vérifiez que UsedIn est coché.
4. Si UsedIn est marqué « Obsolète », cochez « Charger les addons obsolètes ». Le numéro attendu est 16001. Pour vérifier celui du client :

   ```
   /dump select(4, GetBuildInfo())
   ```

## Structure

| Fichier | Rôle |
|---|---|
| `UsedIn.toc` | Déclaration de l'addon pour le jeu |
| `Locale.lua` | Textes anglais et français |
| `Data.lua` | Base des recettes (générée) |
| `Core.lua` | Index composant → recettes, lecture des métiers, filtres, `/usedin` |
| `Tooltip.lua` | Section de l'infobulle |
| `UI.lua` | Fenêtre de recherche |
| `Options.lua` | Panneau des paramètres |
| `tools/gen_data.py` | Script qui régénère `Data.lua` |

Aucune dépendance externe : le client Forever fournit déjà ce qu'il faut (panneau d'options, infobulles).

## Licence

GPL-3.0 (voir `LICENSE`). Les données de recettes viennent de [SkillUp Forever](https://github.com/cjber/skillup-forever), lui aussi sous GPL-3.0.
