local _, ns = ...

-- Texts of the welcome window (first launch) and "What's new" (after an update).
-- Versions go from newest to oldest.
-- For a new version: add an entry at the top of ns.Changelog, change
-- ## Version in UsedIn.toc and replace the text of CHANGELOG.md (CurseForge
-- uses it as the file changelog, see .pkgmeta).

local WELCOME = {
    enUS = {
        "UsedIn shows which crafting recipes use your items.",
        "|cffffd100Tooltip|r: hover an item to see the recipes that use it, with the profession, the level and who can craft it.",
        "|cffffd100/usedin|r: search window. Type a name, Shift-click an item or drag it onto the slot. Hover a recipe to see where to learn it, Shift-click it to share it in chat.",
        "|cffffd100Bags|r: a gold gear marks items used by a recipe.",
        "|cffffd100Protection|r: UsedIn warns you before you destroy or sell a reagent that still levels a profession. Alt-click an item in your bags to lock it.",
        "|cffffd100Mailbox|r: a panel suggests what to send to your other characters, your friends and your guild.",
        "|cffffd100First step|r: open each profession window once on each character, so UsedIn learns your recipes.",
        "Right-click the minimap button for the settings.",
    },
    frFR = {
        "UsedIn indique dans quelles recettes d'artisanat vos objets sont utilisés.",
        "|cffffd100Infobulle|r : survolez un objet pour voir les recettes qui l'utilisent, avec le métier, le niveau et qui peut les fabriquer.",
        "|cffffd100/usedin|r : fenêtre de recherche. Tapez un nom, faites Maj+clic sur un objet ou glissez-le dans la case. Survolez une recette pour savoir où l'apprendre, Maj+clic pour la partager dans le chat.",
        "|cffffd100Sacs|r : un engrenage doré signale les objets utilisés par une recette.",
        "|cffffd100Protection|r : UsedIn vous avertit avant de détruire ou vendre un composant qui fait encore monter un métier. Alt+clic sur un objet des sacs pour le verrouiller.",
        "|cffffd100Boîte aux lettres|r : un panneau propose quoi envoyer à vos autres persos, vos amis et votre guilde.",
        "|cffffd100Première chose à faire|r : ouvrez une fois la fenêtre de chaque métier sur chaque perso, pour que UsedIn enregistre vos recettes.",
        "Clic droit sur le bouton de la minicarte pour les paramètres.",
    },
    deDE = {
        "UsedIn zeigt, in welchen Berufsrezepten deine Gegenstände verwendet werden.",
        "|cffffd100Tooltip|r: Fahre über einen Gegenstand, um die Rezepte zu sehen, die ihn verwenden, mit Beruf, Stufe und wer sie herstellen kann.",
        "|cffffd100/usedin|r: Suchfenster. Gib einen Namen ein, Shift-Klick auf einen Gegenstand oder zieh ihn in das Feld. Fahre über ein Rezept, um zu sehen, wo man es lernt, Shift-Klick teilt es im Chat.",
        "|cffffd100Taschen|r: Ein goldenes Zahnrad markiert Gegenstände, die ein Rezept verwendet.",
        "|cffffd100Schutz|r: UsedIn warnt dich, bevor du ein Reagenz zerstörst oder verkaufst, das noch einen Beruf steigert. Alt-Klick auf einen Gegenstand in den Taschen sperrt ihn.",
        "|cffffd100Briefkasten|r: Ein Fenster schlägt vor, was du deinen anderen Charakteren, Freunden und deiner Gilde schicken kannst.",
        "|cffffd100Zuerst|r: Öffne jedes Berufsfenster einmal auf jedem Charakter, damit UsedIn deine Rezepte kennt.",
        "Rechtsklick auf den Minikarten-Button öffnet die Einstellungen.",
    },
    esES = {
        "UsedIn indica en qué recetas de profesión se usan tus objetos.",
        "|cffffd100Descripción emergente|r: pasa el ratón por un objeto para ver las recetas que lo usan, con la profesión, el nivel y quién puede fabricarlas.",
        "|cffffd100/usedin|r: ventana de búsqueda. Escribe un nombre, haz Mayús+clic en un objeto o arrástralo a la casilla. Pasa el ratón por una receta para ver dónde aprenderla, Mayús+clic para compartirla en el chat.",
        "|cffffd100Bolsas|r: un engranaje dorado marca los objetos que usa alguna receta.",
        "|cffffd100Protección|r: UsedIn te avisa antes de destruir o vender un componente que aún sube una profesión. Alt+clic en un objeto de las bolsas para bloquearlo.",
        "|cffffd100Buzón|r: un panel sugiere qué enviar a tus otros personajes, a tus amigos y a tu hermandad.",
        "|cffffd100Primer paso|r: abre una vez la ventana de cada profesión con cada personaje, para que UsedIn conozca tus recetas.",
        "Clic derecho en el botón del minimapa para los ajustes.",
    },
}

ns.Changelog = {
    {
        version = "0.3.9",
        enUS = {
            "Sharing: your profile now includes the link of each profession you opened, so FindMyCrafter can show it as a clickable link that opens your recipe list. Open each profession window once to share it.",
        },
        frFR = {
            "Partage : votre profil contient maintenant le lien de chaque métier que vous avez ouvert, pour que FindMyCrafter l'affiche en lien cliquable qui ouvre votre liste de recettes. Ouvrez une fois la fenêtre de chaque métier pour le partager.",
        },
        deDE = {
            "Teilen: Dein Profil enthält jetzt den Link jedes Berufs, den du geöffnet hast, damit FindMyCrafter ihn als anklickbaren Link zu deiner Rezeptliste zeigen kann. Öffne jedes Berufsfenster einmal, um ihn zu teilen.",
        },
        esES = {
            "Compartir: tu perfil incluye ahora el enlace de cada profesión que has abierto, para que FindMyCrafter lo muestre como un enlace que abre tu lista de recetas. Abre una vez la ventana de cada profesión para compartirlo.",
        },
    },
    {
        version = "0.3.8.2",
        enUS = {
            "Same content as 0.3.8, published again so that CurseForge lists it for WoW Forever.",
        },
        frFR = {
            "Même contenu que la 0.3.8, publiée de nouveau pour que CurseForge la range bien dans WoW Forever.",
        },
        deDE = {
            "Gleicher Inhalt wie 0.3.8, neu veröffentlicht, damit CurseForge sie für WoW Forever anzeigt.",
        },
        esES = {
            "Mismo contenido que la 0.3.8, publicada de nuevo para que CurseForge la muestre para WoW Forever.",
        },
    },
    {
        version = "0.3.8",
        enUS = {
            "Mail panel and window tabs: two new settings (Mail and sharing) for the \"Could be useful\" suggestions, the items nobody asked for. For your characters: on. For your guild and friends: off by default, so you only see the items they wished for and send nothing unwanted.",
            "Wished items always show, whatever these settings.",
            "Faster: the search waits until you stop typing, and the bags, tooltip and mail panel do less work when your bags change.",
        },
        frFR = {
            "Panneau du courrier et onglets de la fenêtre : deux nouveaux paramètres (Courrier et partage) pour les suggestions « Peut lui servir », les objets que personne n'a demandés. Pour vos persos : activé. Pour la guilde et les amis : désactivé par défaut, vous ne voyez que les objets qu'ils ont souhaités et n'envoyez rien d'inutile.",
            "Les objets souhaités s'affichent toujours, quels que soient ces paramètres.",
            "Plus rapide : la recherche attend que vous arrêtiez de taper, et les sacs, l'infobulle et le panneau du courrier travaillent moins quand vos sacs changent.",
            "Les commandes n'ont plus d'alias en français : utilisez /usedin wishes, mail, profs, welcome, news et help.",
        },
        deDE = {
            "Post-Fenster und Reiter des Fensters: zwei neue Einstellungen (Post und Teilen) für die Vorschläge „Könnte nützen“, also Gegenstände, nach denen niemand gefragt hat. Für deine Charaktere: an. Für Gilde und Freunde: standardmäßig aus, du siehst nur ihre Wunschgegenstände und verschickst nichts Unnötiges.",
            "Wunschgegenstände erscheinen immer, egal wie diese Einstellungen stehen.",
            "Schneller: Die Suche wartet, bis du aufhörst zu tippen, und Taschen, Tooltip und Post-Fenster arbeiten weniger, wenn sich deine Taschen ändern.",
        },
        esES = {
            "Panel del correo y pestañas de la ventana: dos ajustes nuevos (Correo y compartir) para las sugerencias «Le puede servir», los objetos que nadie ha pedido. Para tus personajes: activado. Para hermandad y amigos: desactivado por defecto, solo ves los objetos que desean y no envías nada inútil.",
            "Los objetos deseados siempre aparecen, sea cual sea el ajuste.",
            "Más rápido: la búsqueda espera a que dejes de escribir, y las bolsas, la descripción emergente y el panel del correo trabajan menos cuando cambian tus bolsas.",
        },
    },
    {
        version = "0.3.7",
        enUS = {
            "Tooltip and search window: recipes whose created item isn't in the game (shown as \"item:12779\") are now hidden and no longer counted.",
        },
        frFR = {
            "Infobulle et fenêtre de recherche : les recettes dont l'objet créé n'existe pas en jeu (affichées « item:12779 ») sont maintenant masquées et ne sont plus comptées.",
        },
        deDE = {
            "Tooltip und Suchfenster: Rezepte, deren hergestellter Gegenstand nicht im Spiel ist (angezeigt als „item:12779“), werden jetzt ausgeblendet und nicht mehr mitgezählt.",
        },
        esES = {
            "Descripción emergente y ventana de búsqueda: las recetas cuyo objeto creado no está en el juego (mostradas como «item:12779») ahora se ocultan y ya no se cuentan.",
        },
    },
    {
        version = "0.3.6",
        enUS = {
            "Search window, tooltip and mailbox: items the game hadn't loaded yet no longer show up as a broken link. UsedIn shows the recipe name while it waits, then the real link as soon as the server sends it.",
            "Items the server doesn't know yet show as \"Unknown item\" instead of reloading the window in a loop.",
        },
        frFR = {
            "Fenêtre de recherche, infobulle et boîte aux lettres : les objets pas encore chargés par le jeu ne s'affichent plus en lien cassé. UsedIn montre le nom de la recette en attendant, puis le vrai lien dès que le serveur l'envoie.",
            "Les objets que le serveur ne connaît pas encore s'affichent en « Objet inconnu » au lieu de recharger la fenêtre en boucle.",
        },
        deDE = {
            "Suchfenster, Tooltip und Briefkasten: Gegenstände, die das Spiel noch nicht geladen hat, erscheinen nicht mehr als defekter Link. UsedIn zeigt bis dahin den Rezeptnamen und dann den echten Link, sobald der Server ihn schickt.",
            "Gegenstände, die der Server noch nicht kennt, erscheinen als „Unbekannter Gegenstand“, statt das Fenster ständig neu zu laden.",
        },
        esES = {
            "Ventana de búsqueda, descripción emergente y buzón: los objetos que el juego aún no había cargado ya no aparecen como enlace roto. UsedIn muestra el nombre de la receta mientras espera y luego el enlace real en cuanto llega del servidor.",
            "Los objetos que el servidor aún no conoce aparecen como «Objeto desconocido» en lugar de recargar la ventana sin parar.",
        },
    },
    {
        version = "0.3.5",
        enUS = {
            "Wish shortcut (Alt+Shift-click) on a stack in your bags: the game's split window no longer opens.",
        },
        frFR = {
            "Raccourci de souhait (Maj+Alt+clic) sur une pile dans les sacs : la fenêtre de division du jeu ne s'ouvre plus.",
        },
        deDE = {
            "Wunsch-Kürzel (Alt+Umschalt+Klick) auf einen Stapel in den Taschen: Das Teilen-Fenster des Spiels öffnet sich nicht mehr.",
        },
        esES = {
            "Atajo de deseo (Alt+Mayús+clic) en un montón de las bolsas: ya no se abre la ventana de dividir del juego.",
        },
    },
    {
        version = "0.3.4",
        enUS = {
            "New: wished items. Add an item you want from the search window (\"Wish for it\" button) or from your bags (Alt+Shift-click, can be changed in the settings). A star shows on its slot.",
            "/usedin home screen: new \"Wished by this character\" block, under the locked items.",
            "Your other characters, your guild and your friends see your wishes: the mail panel and the window's tabs offer them these items first, as \"Wished by\".",
            "Locks are now private: UsedIn no longer sends them to anyone, and the mail panel ignores them.",
            "\"Could be useful\" no longer lists reagents that NPC vendors sell (vials, threads, dyes, spices...), unless someone wished for them. Recipes sold by vendors still show.",
            "Settings: new \"Wished items\" section for the shortcut. The bag preview shows a single slot.",
        },
        frFR = {
            "Nouveau : les objets souhaités. Ajoutez un objet que vous voulez depuis la fenêtre de recherche (bouton « Souhaiter ») ou depuis vos sacs (Maj+Alt+clic, modifiable dans les paramètres). Une étoile s'affiche sur sa case.",
            "Accueil de /usedin : nouveau bloc « Souhaités par ce perso », sous les verrouillés.",
            "Vos autres persos, votre guilde et vos amis voient vos souhaits : le panneau du courrier et les onglets de la fenêtre leur proposent ces objets en premier, en « Souhaité par ».",
            "Les verrous deviennent privés : UsedIn ne les envoie plus à personne, et le panneau du courrier les ignore.",
            "« Peut lui servir » ne liste plus les composants vendus par les PNJ (fioles, fils, teintures, épices...), sauf si quelqu'un les souhaite. Les recettes vendues par un PNJ restent proposées.",
            "Paramètres : nouvelle section « Objets souhaités » pour le raccourci. L'aperçu des sacs montre une seule case.",
        },
        deDE = {
            "Neu: Wunschgegenstände. Füge einen Gegenstand, den du willst, im Suchfenster (Schaltfläche „Wünschen“) oder in deinen Taschen hinzu (Alt+Umschalt+Klick, in den Einstellungen änderbar). Ein Stern erscheint auf dem Platz.",
            "Startseite von /usedin: neuer Block „Wünsche dieses Charakters“ unter den gesperrten Gegenständen.",
            "Deine anderen Charaktere, deine Gilde und deine Freunde sehen deine Wünsche: Das Post-Fenster und die Reiter des Fensters schlagen ihnen diese Gegenstände zuerst vor, als „Gewünscht von“.",
            "Sperren sind jetzt privat: UsedIn sendet sie an niemanden mehr, und das Post-Fenster ignoriert sie.",
            "„Könnte nützen“ zeigt keine Reagenzien mehr, die NSC-Händler verkaufen (Phiolen, Fäden, Farben, Gewürze...), außer jemand wünscht sie sich. Von Händlern verkaufte Rezepte erscheinen weiterhin.",
            "Einstellungen: neuer Abschnitt „Wunschgegenstände“ für das Kürzel. Die Taschenvorschau zeigt nur noch einen Platz.",
        },
        esES = {
            "Nuevo: objetos deseados. Añade un objeto que quieras desde la ventana de búsqueda (botón «Desear») o desde tus bolsas (Alt+Mayús+clic, se puede cambiar en los ajustes). Una estrella aparece en su casilla.",
            "Inicio de /usedin: nuevo bloque «Deseados por este personaje», debajo de los bloqueados.",
            "Tus otros personajes, tu hermandad y tus amigos ven tus deseos: el panel del correo y las pestañas de la ventana les proponen estos objetos primero, como «Deseado por».",
            "Los bloqueos ahora son privados: UsedIn ya no los envía a nadie, y el panel del correo los ignora.",
            "«Le puede servir» ya no muestra componentes que venden los PNJ (viales, hilos, tintes, especias...), salvo si alguien los desea. Las recetas vendidas por PNJ siguen apareciendo.",
            "Ajustes: nueva sección «Objetos deseados» para el atajo. La vista previa de las bolsas muestra una sola casilla.",
        },
    },
    {
        version = "0.3.3",
        enUS = {
            "/usedin window: tabs on the right. \"My characters\" and \"Guild and friends\" list the reagents in your bags useful to them, even away from the mailbox.",
            "Mailbox panel: a friend's character no longer shows twice (first name alone, then full name): UsedIn now sends the full character name.",
            "Battle.net friends: all the characters of a friend's account show under \"Friends\", not only the one they play (both of you need this version).",
            "Sharing: data received from other players is checked (names, sizes), so a forged message can't fill your saved data or show odd text.",
            "Settings: Tooltip and Display are now separate sections, labels are shorter so none get cut off, and \"My recipes first\" is now greyed out with \"Only learned recipes\" instead of \"Only my professions\".",
            "Settings: the filters only apply to the tooltip (and bag markers). The search window has its own filters, reset each time it opens.",
            "Settings: the Bags section shows a live preview of a bag slot.",
        },
        frFR = {
            "Fenêtre /usedin : onglets à droite. « Mes persos » et « Guilde et amis » listent les composants de vos sacs qui leur sont utiles, même loin de la boîte aux lettres.",
            "Boîte aux lettres : un perso d'ami n'apparaît plus en double (prénom seul, puis nom complet) : UsedIn envoie maintenant le nom complet du perso.",
            "Amis Battle.net : tous les persos du compte d'un ami apparaissent dans « Amis », pas seulement celui qu'il joue (il faut cette version des deux côtés).",
            "Partage : les données reçues des autres joueurs sont vérifiées (noms, tailles), un message trafiqué ne peut plus remplir vos données ni afficher de texte bizarre.",
            "Paramètres : Infobulle et Affichage sont des sections séparées, les libellés sont raccourcis pour ne plus être coupés, et « Mes recettes en premier » se grise maintenant avec « Seulement les recettes apprises » au lieu de « Seulement mes métiers ».",
            "Paramètres : les filtres ne s'appliquent qu'à l'infobulle (et aux marqueurs des sacs). La fenêtre de recherche a ses propres filtres, remis à zéro à chaque ouverture.",
            "Paramètres : la section Sacs montre un aperçu en direct d'une case de sac.",
        },
        deDE = {
            "Fenster /usedin: Reiter rechts. „Meine Charaktere“ und „Gilde und Freunde“ zeigen die Reagenzien in deinen Taschen, die ihnen nützen, auch fern vom Briefkasten.",
            "Briefkasten: Ein Charakter eines Freundes erscheint nicht mehr doppelt (nur Vorname, dann voller Name): UsedIn sendet jetzt den vollen Charakternamen.",
            "Battle.net-Freunde: Alle Charaktere eines Freundeskontos erscheinen unter „Freunde“, nicht nur der gespielte (beide brauchen diese Version).",
            "Teilen: Von anderen Spielern empfangene Daten werden geprüft (Namen, Größen), eine gefälschte Nachricht kann deine Daten nicht mehr füllen oder seltsamen Text anzeigen.",
            "Einstellungen: Tooltip und Anzeige sind getrennte Abschnitte, kürzere Beschriftungen werden nicht mehr abgeschnitten, und „Meine Rezepte zuerst“ wird jetzt mit „Nur erlernte Rezepte“ statt „Nur meine Berufe“ ausgegraut.",
            "Einstellungen: Die Filter gelten nur für den Tooltip (und die Taschenmarkierungen). Das Suchfenster hat eigene Filter, die bei jedem Öffnen zurückgesetzt werden.",
            "Einstellungen: Der Abschnitt Taschen zeigt eine Live-Vorschau eines Taschenplatzes.",
        },
        esES = {
            "Ventana /usedin: pestañas a la derecha. «Mis personajes» y «Hermandad y amigos» muestran los componentes de tus bolsas que les son útiles, incluso lejos del buzón.",
            "Buzón: el personaje de un amigo ya no aparece dos veces (solo el nombre y luego el nombre completo): UsedIn ahora envía el nombre completo del personaje.",
            "Amigos de Battle.net: todos los personajes de la cuenta de un amigo aparecen en «Amigos», no solo el que juega (ambos necesitáis esta versión).",
            "Compartir: los datos recibidos de otros jugadores se comprueban (nombres, tamaños), un mensaje falsificado ya no puede llenar tus datos ni mostrar texto extraño.",
            "Ajustes: Descripción y Visualización son secciones separadas, las etiquetas son más cortas para que no se corten y «Mis recetas primero» ahora se desactiva con «Solo recetas aprendidas» en lugar de «Solo mis profesiones».",
            "Ajustes: los filtros solo se aplican a la descripción emergente (y a las marcas de las bolsas). La ventana de búsqueda tiene sus propios filtros, que se reinician al abrirla.",
            "Ajustes: la sección Bolsas muestra una vista previa en directo de una casilla de bolsa.",
        },
    },
    {
        version = "0.3.2",
        enUS = {
            "Mailbox panel: names no longer end with \"-\", nameless entries are gone, and a guildmate who is also a Battle.net friend shows once.",
            "Mailbox panel: the guild is checked with the guild roster, so every guild member is listed under \"Guild\". A guild member who is also a friend shows once in \"All\", and in both the \"Guild\" and \"Friends\" tabs.",
            "Mailbox panel: under each character, the reagents it asked for (\"Wanted by\") come first, then those that could be useful.",
            "Battle.net friends: also found when the game reports them without a character name or WoW version (seen on Forever).",
        },
        frFR = {
            "Boîte aux lettres : les noms ne finissent plus par « - », les entrées sans nom ont disparu, et un membre de guilde qui est aussi ami Battle.net n'apparaît qu'une fois.",
            "Boîte aux lettres : la guilde est vérifiée avec la liste des membres, donc chaque membre de la guilde est classé « Guilde ». Un membre de la guilde qui est aussi ami apparaît une fois dans « Tous », et dans les onglets « Guilde » et « Amis ».",
            "Boîte aux lettres : sous chaque perso, les composants qu'il cherche (« Cherché par ») passent en premier, puis ceux qui peuvent lui servir.",
            "Amis Battle.net : aussi trouvés quand le jeu ne donne ni nom de perso ni version de WoW (vu sur Forever).",
        },
        deDE = {
            "Briefkasten: Namen enden nicht mehr mit „-“, Einträge ohne Namen sind weg, und ein Gildenmitglied, das auch Battle.net-Freund ist, erscheint nur einmal.",
            "Briefkasten: Die Gilde wird über die Mitgliederliste geprüft, jedes Gildenmitglied steht unter „Gilde“. Ein Gildenmitglied, das auch Freund ist, erscheint einmal unter „Alle“ und in den Reitern „Gilde“ und „Freunde“.",
            "Briefkasten: Unter jedem Charakter stehen zuerst die gesuchten Reagenzien („Gesucht von“), dann die, die nützen könnten.",
            "Battle.net-Freunde: werden auch gefunden, wenn das Spiel weder Charaktername noch WoW-Version liefert (auf Forever gesehen).",
        },
        esES = {
            "Buzón: los nombres ya no terminan en «-», desaparecen las entradas sin nombre y un miembro de la hermandad que también es amigo de Battle.net aparece una sola vez.",
            "Buzón: la hermandad se comprueba con la lista de miembros, así que cada miembro aparece en «Hermandad». Un miembro que también es amigo aparece una vez en «Todos» y en las pestañas «Hermandad» y «Amigos».",
            "Buzón: bajo cada personaje aparecen primero los componentes que busca («Buscado por») y luego los que le pueden servir.",
            "Amigos de Battle.net: también se detectan cuando el juego no da nombre de personaje ni versión de WoW (visto en Forever).",
        },
    },
    {
        version = "0.3.1",
        enUS = {
            "Mailbox panel: a friend who is also in your guild shows only once.",
            "Required skill of recipes learned from an item (it showed as 1).",
            "Your professions: weapon skills no longer listed, no more duplicates, and a profession read from its window stays listed.",
            "The /usedin list keeps its scroll position when it refreshes.",
        },
        frFR = {
            "Boîte aux lettres : un ami qui est aussi dans votre guilde n'apparaît plus qu'une fois.",
            "Niveau requis des recettes apprises par un objet (il s'affichait à 1).",
            "Vos métiers : plus de compétences d'arme ni de doublons, et un métier lu dans sa fenêtre reste affiché.",
            "La liste de /usedin garde sa position de défilement quand elle se met à jour.",
        },
        deDE = {
            "Briefkasten: Ein Freund, der auch in deiner Gilde ist, erscheint nur noch einmal.",
            "Benötigte Fertigkeit von Rezepten, die man über einen Gegenstand lernt (zeigte 1 an).",
            "Deine Berufe: keine Waffenfertigkeiten und Doppelungen mehr, und ein im Berufsfenster gelesener Beruf bleibt sichtbar.",
            "Die Liste von /usedin behält beim Aktualisieren ihre Scrollposition.",
        },
        esES = {
            "Buzón: un amigo que también está en tu hermandad aparece una sola vez.",
            "Nivel requerido de las recetas que se aprenden con un objeto (mostraba 1).",
            "Tus profesiones: sin habilidades de armas ni duplicados, y una profesión leída en su ventana sigue apareciendo.",
            "La lista de /usedin conserva su posición de desplazamiento al actualizarse.",
        },
    },
    {
        version = "0.3.0",
        enUS = {
            "Warning when you put a locked item in the trade window (new lock setting, on by default).",
            "Any item can be locked to keep it safe. Only locked reagents are offered in the mailbox panel.",
        },
        frFR = {
            "Avertissement quand vous placez un objet verrouillé dans la fenêtre d'échange (nouveau réglage du verrou, activé par défaut).",
            "Tout objet peut être verrouillé pour le protéger. Seuls les composants verrouillés sont proposés au courrier.",
        },
        deDE = {
            "Warnung, wenn du einen gesperrten Gegenstand ins Handelsfenster legst (neue Sperr-Einstellung, standardmäßig an).",
            "Jeder Gegenstand kann zum Schutz gesperrt werden. Nur gesperrte Reagenzien erscheinen im Briefkasten-Fenster.",
        },
        esES = {
            "Aviso al poner un objeto bloqueado en la ventana de comercio (nuevo ajuste de bloqueo, activado por defecto).",
            "Cualquier objeto se puede bloquear para protegerlo. Solo los componentes bloqueados aparecen en el panel del buzón.",
        },
    },
    {
        version = "0.2.0",
        enUS = {
            "English, French, German and Spanish.",
            "Where to learn each recipe, with vendor names and coordinates.",
            "Share a recipe in chat with Shift-click, with where to get it.",
            "Who can craft each recipe, and level colors.",
            "Gold gear (and optional gold frame) on reagents in your bags.",
            "Minimap button.",
            "Warning before destroying or selling a useful reagent.",
            "Per-character locks: protection when destroying, selling to a vendor and at the auction house.",
            "Mailbox panel: reagents and recipes to send to your characters, friends and guild.",
            "Profile sharing with friends and guild, with a sync button.",
            "Settings grouped in sections.",
            "/usedin window: a home screen (bag reagents, professions, locked items, tips) and an item card (counts, recipes per profession, who else can use it).",
        },
        frFR = {
            "Anglais, français, allemand et espagnol.",
            "Où apprendre chaque recette, avec le nom et les coordonnées des marchands.",
            "Partage d'une recette dans le chat par Maj+clic, avec l'endroit où l'obtenir.",
            "Qui peut fabriquer chaque recette, et couleurs selon le niveau.",
            "Engrenage doré (et cadre doré en option) sur les composants des sacs.",
            "Bouton de minicarte.",
            "Avertissement avant de détruire ou vendre un composant utile.",
            "Verrous propres à chaque perso : protection contre la destruction, la vente au marchand et à l'hôtel des ventes.",
            "Panneau de la boîte aux lettres : composants et recettes à envoyer à vos persos, amis et guilde.",
            "Partage des profils avec amis et guilde, avec un bouton de synchro.",
            "Paramètres rangés en sections.",
            "Fenêtre /usedin : écran d'accueil (composants des sacs, métiers, objets verrouillés, astuces) et fiche de l'objet (quantités, recettes par métier, à qui il est utile).",
        },
        deDE = {
            "Englisch, Französisch, Deutsch und Spanisch.",
            "Wo man jedes Rezept lernt, mit Händlernamen und Koordinaten.",
            "Rezept per Shift-Klick im Chat teilen, mit Bezugsquelle.",
            "Wer jedes Rezept herstellen kann, und Farben nach Stufe.",
            "Goldenes Zahnrad (und optional goldener Rahmen) auf Reagenzien in den Taschen.",
            "Minikarten-Button.",
            "Warnung vor dem Zerstören oder Verkaufen eines nützlichen Reagenzes.",
            "Sperren pro Charakter: Schutz beim Zerstören, beim Verkauf an Händler und im Auktionshaus.",
            "Briefkasten-Fenster: Reagenzien und Rezepte für deine Charaktere, Freunde und Gilde.",
            "Profile mit Freunden und Gilde teilen, mit Sync-Button.",
            "Einstellungen in Abschnitten.",
            "Fenster /usedin: Startseite (Reagenzien in den Taschen, Berufe, gesperrte Gegenstände, Tipps) und Gegenstandsübersicht (Mengen, Rezepte pro Beruf, wem er nützt).",
        },
        esES = {
            "Inglés, francés, alemán y español.",
            "Dónde aprender cada receta, con nombre y coordenadas de los mercaderes.",
            "Compartir una receta en el chat con Mayús+clic, con dónde conseguirla.",
            "Quién puede fabricar cada receta, y colores según el nivel.",
            "Engranaje dorado (y marco dorado opcional) en los componentes de las bolsas.",
            "Botón del minimapa.",
            "Aviso antes de destruir o vender un componente útil.",
            "Bloqueos por personaje: protección al destruir, al vender a un mercader y en la casa de subastas.",
            "Panel del buzón: componentes y recetas para enviar a tus personajes, amigos y hermandad.",
            "Compartir perfiles con amigos y hermandad, con botón de sincronización.",
            "Ajustes agrupados en secciones.",
            "Ventana /usedin: pantalla de inicio (componentes de las bolsas, profesiones, objetos bloqueados, consejos) y ficha del objeto (cantidades, recetas por profesión, a quién le sirve).",
        },
    },
}

local function Localized(t)
    local locale = GetLocale()
    if locale == "esMX" then locale = "esES" end
    return t[locale] or t.enUS
end

function ns.WelcomeLines()
    return Localized(WELCOME)
end

-- Entries newer than version "since" (all of them if since is nil).
function ns.ChangesSince(since)
    local list = {}
    for _, entry in ipairs(ns.Changelog) do
        if since and entry.version == since then break end
        table.insert(list, { version = entry.version, lines = Localized(entry) })
    end
    return list
end
