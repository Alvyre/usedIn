# UsedIn

![WoW Forever](https://img.shields.io/badge/WoW%20Forever-1.60.1%20(16001)-f8b700?logo=battledotnet&logoColor=white)

[English](README.md) · **Français**

Addon pour **World of Warcraft: Forever**. Il indique dans quelles recettes d'artisanat un composant est utilisé.

## Fonctions

- **Infobulle** : survolez un objet, la section « Utilisé dans » liste les recettes, le métier et le niveau requis.
- **`/usedin`** ouvre la fenêtre de recherche :
  - tapez un nom d'objet (ou une partie) ;
  - ou cliquez dans le champ puis Maj+clic sur un objet de vos sacs pour coller son lien ;
  - ou glissez un objet dans la case à gauche.

  À l'ouverture, la fenêtre montre les composants de vos sacs, vos métiers, vos objets verrouillés et quelques astuces. Le bouton « Souhaiter » à côté de « Verrouillés » ajoute l'objet affiché à vos souhaits. Sans objet affiché, il devient « Souhaités (N) » et les liste. Clic droit sur la case (ou glisser l'objet hors de la case) le retire, et le bouton « Précédent » revient à l'écran d'avant. Une fois un objet choisi, une fiche indique combien vous en avez, combien de recettes l'utilisent (par métier) et à quels persos il serait utile.
- **Onglets de la fenêtre** (à droite, comme à la banque) : « Recherche » (l'écran ci-dessus, par défaut), « Mes persos » et « Guilde et amis ». Ces deux derniers listent les objets de vos sacs pour vos autres persos, ou pour votre guilde et vos amis, même loin de la boîte aux lettres : d'abord leurs objets souhaités, puis ce qui peut leur servir. Clic sur un objet : ses recettes.
- **`/usedin Lin`** ouvre la fenêtre et cherche directement « Lin ».
- **Où apprendre** : en survolant une recette dans la fenêtre, l'infobulle indique où l'apprendre (entraîneur et prix, marchands par zone, butin, quête, réputation requise).
- **Partage dans le chat** : Maj+clic sur une recette dans la fenêtre insère son lien dans le chat. Si votre personnage ne la connaît pas, UsedIn ajoute où l'obtenir, par exemple « [Recette : …] Disponible : à l'achat chez un marchand (zone 1, zone 2) ».
- **Protection des composants** : avant de détruire ou de vendre un composant qui sert encore à monter un métier (recette connue en orange, jaune ou vert), UsedIn affiche un avertissement et propose de le racheter. Vous pouvez aussi verrouiller n'importe quel objet (Alt+clic dans les sacs, bouton « Verrouiller » de la fenêtre, ou `/usedin lock [lien]`) : il ne peut plus être détruit, il est racheté automatiquement si vous le vendez, un avertissement s'affiche si vous le mettez à l'hôtel des ventes ou dans une fenêtre d'échange, et un cadenas s'affiche sur sa case. Chaque perso a ses propres verrous, et ils restent privés : UsedIn ne les envoie jamais à votre guilde ni à vos amis, et le panneau du courrier les ignore. `/usedin locks` liste les objets verrouillés du perso.
- **Objets souhaités** : ajoutez à vos souhaits un objet que vous voulez, depuis la fenêtre de recherche (bouton « Souhaiter ») ou depuis vos sacs (Maj+Alt+clic par défaut, voir les paramètres). Aussi `/usedin wish [lien]`, `/usedin unwish [lien]` et `/usedin souhaits`. Une étoile s'affiche sur la case. Vos autres persos, votre guilde et vos amis voient vos souhaits : leur panneau du courrier et les onglets de leur fenêtre vous proposent ces objets en premier, en « Souhaité par … ». Chaque perso a ses propres souhaits.
- **Panneau du courrier** : à côté de la boîte aux lettres, UsedIn liste les composants de vos sacs utiles à vos autres personnages de la même faction, sur le même royaume ou un royaume connecté, c'est-à-dire utilisés par une recette qu'ils connaissent et qui leur rapporte encore des points. Il propose aussi les recettes (parchemins, plans, formules) aux persos qui ont le métier et ne les connaissent pas encore. Les objets souhaités par un perso passent en premier. Les composants vendus par les PNJ (fioles, fils, teintures, épices, flux...) n'apparaissent que si quelqu'un les souhaite ; les recettes vendues par un PNJ restent proposées. Les objets sont groupés par destinataire (groupes pliables), avec des onglets Tous, Mes persos, Guilde et Amis. Un clic remplit le destinataire et joint l'objet. Si un perso n'apparaît pas, voir [Dépannage](#dépannage). La flèche en haut replie le panneau en une languette contre la boîte aux lettres.
- **Partage avec amis et guilde** (activé par défaut, une case pour chacun) : UsedIn échange avec les joueurs qui ont aussi l'addon leurs métiers, niveaux, recettes connues et objets souhaités. Les objets verrouillés ne sont jamais envoyés. Leurs personnages apparaissent alors dans le panneau du courrier, avec l'âge des données. Seuls les joueurs connectés qui ont UsedIn répondent, et rien n'est envoyé en instance. Le bouton de synchro en bas du panneau du courrier redemande les profils, au plus une fois toutes les 5 minutes. Vos amis Battle.net reçoivent aussi le nom de vos autres persos, pour les voir tous comme amis. La guilde ne reçoit jamais cette liste.
- **Marqueur dans les sacs** : un engrenage doré dans le coin haut-droit de la case, et en option un cadre doré lumineux, signalent les objets qui servent à au moins une recette (selon les filtres de l'infobulle).
- **Bouton de minicarte** : clic gauche ouvre la fenêtre, clic droit les paramètres, glisser pour le déplacer. UsedIn apparaît aussi dans le menu des addons de la minicarte.
- **Langues** : anglais, français, allemand et espagnol, selon la langue du client.
- **Bienvenue et nouveautés** : au premier lancement, une fenêtre présente l'addon. Après une mise à jour, elle liste les changements. `/usedin bienvenue` et `/usedin news` la rouvrent.
- **`/usedin options`** ouvre les paramètres (aussi dans Échap > Options > AddOns > UsedIn).

## Paramètres

| Section | Option | Effet |
|---|---|---|
| Infobulle | Recettes dans l'infobulle | Active ou coupe la section « Utilisé dans » |
| | Nombre de recettes affichées | Lignes avant « … et N autres » |
| | Seulement mes métiers | Masque les recettes des métiers que le personnage n'a pas |
| | Seulement les recettes apprises | Masque les recettes non apprises |
| | Inclure tous mes personnages | Les deux filtres précédents valent pour tous les personnages du compte |
| Affichage (infobulle et recherche) | Mes recettes en premier | Les recettes que connaît le personnage actif passent en haut (grisée avec « Seulement les recettes apprises », où toutes les recettes affichées sont déjà connues) |
| | Afficher qui peut le fabriquer | Coche et noms des personnages qui connaissent la recette |
| | Couleur selon le niveau | Niveau de la recette en orange, jaune, vert ou gris selon la compétence du personnage |
| Sacs | Engrenage doré | Engrenage sur les objets des sacs utilisés par une recette |
| | Cadre doré lumineux | Bordure dorée lumineuse autour de la case (désactivé par défaut) |
| | Aperçu | Une case d'exemple qui change quand vous cochez les options |
| Protection des composants | Avertir si composant utile | Avertissement et proposition de rachat quand vous détruisez ou vendez un composant encore utile |
| | Verrou : pas de destruction | Un objet verrouillé ne peut pas être détruit (activé par défaut) |
| | Verrou : racheter si vendu | Un objet verrouillé vendu au marchand est racheté aussitôt (activé par défaut) |
| | Verrou : alerte aux enchères | Avertissement quand on met en vente un objet verrouillé, avec le choix de le retirer (activé par défaut) |
| | Verrou : alerte à l'échange | Avertissement quand on place un objet verrouillé dans la fenêtre d'échange, avec le choix de le retirer (activé par défaut) |
| | Raccourci de verrouillage | Touche + clic gauche sur un objet des sacs pour le verrouiller ou le déverrouiller |
| | Touche de verrouillage | Alt (par défaut), Ctrl, Maj ou une combinaison. Ctrl et Maj entrent en conflit avec la cabine d'essayage et les liens |
| Objets souhaités | Raccourci de souhait | Touche + clic gauche sur un objet des sacs pour l'ajouter à vos souhaits ou l'en retirer |
| | Touche de souhait | Maj+Alt (par défaut). Si c'est la même que celle du verrou, le verrou passe en premier |
| Courrier et partage | Panneau du courrier | Affiche ou masque le panneau à côté de la boîte aux lettres (activé par défaut) |
| | Partager avec ma guilde | Échange des profils avec les membres de la guilde qui ont UsedIn (activé par défaut) |
| | Partager avec mes amis | Pareil avec les amis connectés, y compris Battle.net (activé par défaut) |
| Divers | Bouton de minicarte | Affiche ou masque le bouton |

Les trois filtres valent pour l'infobulle et les marqueurs des sacs. La fenêtre de recherche a ses propres filtres : ils repartent décochés (tous mes persos comptés) à chaque ouverture, et ne changent jamais les paramètres.

En jeu, survolez une option pour lire ce qu'elle fait.

Pour que « recettes apprises » fonctionne, ouvrez une fois la fenêtre de chaque métier sur chaque personnage. UsedIn y lit la liste des recettes apprises et l'enregistre.

## Données

- `Data.lua` contient les 2 509 recettes du client Forever (build 1.60.1.71139), nouveautés de Forever, enchantements et poisons compris. Elles viennent de [SkillUp Forever](https://github.com/cjber/skillup-forever) (licence GPL-3.0), qui les extrait des fichiers du jeu.
- Le niveau de chaque recette prend la couleur de difficulté du jeu (rouge, orange, jaune, vert, gris) selon la compétence du personnage.
- Si une recette manque, UsedIn l'ajoute quand vous ouvrez la fenêtre du métier concerné.
- En donjon, Forever masque certaines données d'infobulle aux addons. La section « Utilisé dans » peut alors ne pas s'afficher ; `/usedin` fonctionne toujours.
- Les noms et positions des marchands (`Npcs.lua`, `Locales/Npcs_*.lua`) viennent de [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0). Les marchands absents de QuestieDB s'affichent avec leur zone seulement. La liste des composants vendus par les PNJ (`VendorItems.lua`) vient aussi de QuestieDB.
- Les sources d'apprentissage et le niveau requis (`Sources.lua`, 2 195 recettes) viennent de [WhatsTraining](https://github.com/fusionpit/WhatsTraining) (licence MIT). Les fichiers du jeu donnent 1 comme niveau requis pour beaucoup de recettes apprises par un objet : UsedIn prend alors le niveau de WhatsTraining, ou n'affiche pas de niveau s'il n'en a pas.

Pour mettre à jour les données : `python3 tools/gen_data.py <dossier Data de skillup-forever> Data.lua` , `python3 tools/gen_sources.py <dossier WhatsTraining> Sources.lua`, puis `python3 tools/gen_npcs.py <dossier QuestieDB> Sources.lua .` et `python3 tools/gen_vendor_items.py <dossier QuestieDB> Data.lua .` (nécessite `pip install lupa`).

## Dépannage

Ces commandes affichent seulement dans votre propre fenêtre de chat. Elles n'envoient rien aux autres joueurs.

| Commande | Quand l'utiliser |
|---|---|
| `/usedin courrier` (ou `mail`) | Un de vos persos n'apparaît pas dans le panneau du courrier. Liste vos autres persos avec leur faction, leur royaume et leurs objets souhaités, et dit pourquoi l'un d'eux est masqué. |
| `/usedin metiers` (ou `profs`) | Un métier manque ou est faux. Liste les métiers vus par le jeu et ceux que UsedIn a gardés. Collez le résultat dans votre signalement de bug. |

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
| `Locale.lua` | Textes en anglais (par défaut), français, allemand et espagnol, choisis selon la langue du client |
| `Data.lua` | Base des recettes (générée) |
| `Sources.lua` | Où apprendre chaque recette (générée) |
| `Npcs.lua`, `Locales/` | Noms et positions des marchands (générés) |
| `VendorItems.lua` | Composants vendus par les PNJ, écartés des suggestions (généré) |
| `Core.lua` | Index composant → recettes, lecture des métiers, filtres, `/usedin` |
| `Learn.lua` | Section « Où apprendre » |
| `Tooltip.lua` | Section de l'infobulle |
| `Bags.lua` | Marqueur sur les objets des sacs |
| `Protect.lua` | Avertissements, verrouillage et rachat |
| `Wishes.lua` | Objets souhaités |
| `Comm.lua` | Partage des profils par messages d'addon |
| `Mail.lua` | Panneau du courrier |
| `Home.lua` | Écran d'accueil de la fenêtre de recherche |
| `UI.lua` | Fenêtre de recherche, fiche de l'objet et onglets |
| `Minimap.lua` | Bouton de minicarte |
| `Options.lua` | Panneau des paramètres |
| `Changelog.lua` | Textes de bienvenue et liste des changements par version |
| `Welcome.lua` | Fenêtre de bienvenue et « Quoi de neuf » |
| `tools/gen_data.py` | Script qui régénère `Data.lua` |
| `tools/gen_sources.py` | Script qui régénère `Sources.lua` |
| `tools/gen_npcs.py` | Script qui régénère `Npcs.lua` et `Locales/` |
| `tools/gen_vendor_items.py` | Script qui régénère `VendorItems.lua` |

Aucune dépendance externe : le client Forever fournit déjà ce qu'il faut (panneau d'options, infobulles).

## Licence

GPL-3.0 (voir `LICENSE`). Les données de recettes viennent de [SkillUp Forever](https://github.com/cjber/skillup-forever), lui aussi sous GPL-3.0. Les sources d'apprentissage viennent de [WhatsTraining](https://github.com/fusionpit/WhatsTraining), sous licence MIT (Copyright (c) 2019), compatible avec la GPL-3.0. Les données de PNJ viennent de [QuestieDB](https://github.com/Questie/QuestieDB), que l'équipe Questie autorise à réutiliser sous GPL-3.0. Le texte complet de la licence MIT est livré dans `LICENSES/WhatsTraining-MIT.txt`, et `CREDITS.md` liste toutes les sources dans le paquet de l'addon.
