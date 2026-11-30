local _, ns = ...

local L = {
    USED_IN = "Used in",
    USED_IN_COUNT = "Used in (%d)",
    COL_RECIPE = "Recipe",
    COL_PROF = "Profession",
    COL_CHARS = "Known by",
    RECIPES = "%d recipe(s)",
    AND_MORE = "… and %d more (/usedin)",
    SEARCH_TITLE = "UsedIn",
    SEARCH_HINT = "Item name, or shift-click an item",
    DROP_HINT = "Drop an item here",
    NO_RESULT = "No recipe uses this item.",
    NOT_FOUND = "No matching item.",
    SKILL = "skill %d",
    LEARNED_BY = "Known by: %s",
    OPT_TOOLTIP = "Show recipes in item tooltips",
    OPT_TOOLTIP_DESC = "Adds a \"Used in\" section to item tooltips.",
    OPT_MY_PROFS = "Only my professions",
    OPT_MY_PROFS_DESC = "Only show recipes from professions your character has.",
    OPT_LEARNED = "Only learned recipes",
    OPT_LEARNED_DESC = "Only show recipes your character has learned. Open each profession window once so UsedIn can record them.",
    OPT_ACCOUNT = "Include all my characters",
    OPT_ACCOUNT_DESC = "The two filters above take every character of the account into account.",
    OPT_MAX_LINES = "Recipes shown in tooltip",
    SCANNED = "UsedIn: %d recipes recorded for %s.",
    HELP = "/usedin [item name or link] opens the search window. /usedin options opens the settings.",
}

if GetLocale() == "frFR" then
    L.USED_IN = "Utilisé dans"
    L.USED_IN_COUNT = "Utilisé dans (%d)"
    L.COL_RECIPE = "Recette"
    L.COL_PROF = "Métier"
    L.COL_CHARS = "Perso"
    L.RECIPES = "%d recette(s)"
    L.AND_MORE = "… et %d autres (/usedin)"
    L.SEARCH_HINT = "Nom d'objet, ou Maj+clic sur un objet"
    L.DROP_HINT = "Glissez un objet ici"
    L.NO_RESULT = "Aucune recette n'utilise cet objet."
    L.NOT_FOUND = "Aucun objet correspondant."
    L.SKILL = "niveau %d"
    L.LEARNED_BY = "Connue par : %s"
    L.OPT_TOOLTIP = "Afficher les recettes dans l'infobulle"
    L.OPT_TOOLTIP_DESC = "Ajoute une section « Utilisé dans » aux infobulles des objets."
    L.OPT_MY_PROFS = "Seulement mes métiers"
    L.OPT_MY_PROFS_DESC = "N'affiche que les recettes des métiers de votre personnage."
    L.OPT_LEARNED = "Seulement les recettes apprises"
    L.OPT_LEARNED_DESC = "N'affiche que les recettes apprises. Ouvrez une fois chaque fenêtre de métier pour que UsedIn les enregistre."
    L.OPT_ACCOUNT = "Inclure tous mes personnages"
    L.OPT_ACCOUNT_DESC = "Les deux filtres ci-dessus tiennent compte de tous les personnages du compte."
    L.OPT_MAX_LINES = "Recettes affichées dans l'infobulle"
    L.SCANNED = "UsedIn : %d recettes enregistrées pour %s."
    L.HELP = "/usedin [nom ou lien d'objet] ouvre la fenêtre de recherche. /usedin options ouvre les paramètres."
end

ns.L = L

-- Noms de secours si l'API du jeu ne renvoie pas le nom localisé du métier.
ns.ProfessionNames = {
    [171] = { "Alchemy", "Alchimie" },
    [164] = { "Blacksmithing", "Forge" },
    [333] = { "Enchanting", "Enchantement" },
    [202] = { "Engineering", "Ingénierie" },
    [165] = { "Leatherworking", "Travail du cuir" },
    [186] = { "Mining", "Minage" },
    [197] = { "Tailoring", "Couture" },
    [185] = { "Cooking", "Cuisine" },
    [129] = { "First Aid", "Secourisme" },
    [182] = { "Herbalism", "Herboristerie" },
    [356] = { "Fishing", "Pêche" },
    [393] = { "Skinning", "Dépeçage" },
    [40] = { "Poisons", "Poisons" },
}
