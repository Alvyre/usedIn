# UsedIn

![WoW Forever](https://img.shields.io/badge/WoW%20Forever-1.60.1%20(16001)-f8b700?logo=battledotnet&logoColor=white)

**English** · [Français](README.fr.md)

Addon for **World of Warcraft: Forever**. It shows which crafting recipes use a reagent.

## Features

- **Tooltip**: hover an item and the "Used in" section lists the recipes, their profession and the required skill.
- **`/usedin`** opens the search window:
  - type an item name (or part of it);
  - or click in the field, then Shift-click an item in your bags to paste its link;
  - or drag an item onto the slot on the left.

  When it opens, the window shows the reagents in your bags, your professions, your locked items and a few tips. The "Wish for it" button next to "Locked" adds the shown item to your wishes. With no item shown, it reads "Wished (N)" and lists them. Right-click the slot (or drag the item out of it) to remove it, and the "Back" button returns to the previous screen. Once an item is picked, a card shows how many you have, how many recipes use it (per profession) and which characters could use it.
- **Window tabs** (on the right, like the bank): "Search" (the screen above, the default), "My characters" and "Guild and friends". The last two list the items in your bags for your other characters, or for your guild and friends, even away from the mailbox: their wished items first, then what could be useful to them. Click an item to see its recipes.
- **`/usedin Linen`** opens the window and searches for "Linen" right away.
- **Where to learn**: hover a recipe in the window and the tooltip shows where to learn it (trainer and price, vendors by zone, drop, quest, required reputation).
- **Share in chat**: Shift-click a recipe in the window to insert its link in chat. If your character doesn't know it, UsedIn adds where to get it, for example "[Recipe: …] Available: sold by a vendor (zone 1, zone 2)".
- **Reagent protection**: before you destroy or sell a reagent that still levels a profession (known recipe in orange, yellow or green), UsedIn shows a warning and offers to buy it back. You can also lock any item (Alt-click in your bags, the "Lock" button in the window, or `/usedin lock [link]`): it can no longer be destroyed, it is bought back automatically if you sell it, a warning shows if you put it up at the auction house or in a trade window, and a padlock shows on its slot. Each character has its own locks, and they stay private: UsedIn never sends them to your guild or friends, and the mail panel ignores them. `/usedin locks` lists the character's locked items.
- **Wished items**: add an item you want to your wishes, from the search window ("Wish for it" button) or from your bags (Alt+Shift-click by default, see settings). Also `/usedin wish [link]`, `/usedin unwish [link]` and `/usedin wishes`. A star shows on the slot. Your other characters, your guild and your friends see your wishes: their mail panel and their window tabs offer you these items first, as "Wished by …". Each character has its own wishes.
- **Mail panel**: next to the mailbox, UsedIn lists the reagents in your bags that are useful to your other characters of the same faction, on the same realm or a connected realm. Useful means used by a recipe they know that still gives them skill points. It also suggests recipes (scrolls, plans, formulas) to characters who have the profession and don't know them yet. Items a character wished for come first. Reagents that NPC vendors sell (vials, threads, dyes, spices, flux...) only show when someone wished for them; recipes sold by vendors still show. Items are grouped by recipient (foldable groups), with All, My characters, Guild and Friends tabs. A click fills in the recipient and attaches the item. If a character doesn't show up, see [Troubleshooting](#troubleshooting). The arrow at the top folds the panel into a small tab against the mailbox.
- **Sharing with friends and guild** (on by default, one checkbox each): UsedIn exchanges professions, skill levels, profession links, known recipes and wished items with players who also run the addon. Their characters then show up in the mail panel, with the age of the data. Only online players with UsedIn answer, and nothing is sent while in an instance. The sync button at the bottom of the mail panel asks for profiles again, at most once every 5 minutes. Locked items are never sent. Battle.net friends also get the names of your other characters, so all of them show as friends. The guild never gets this list. These messages are addon messages: they never show in chat.
- **Bag marker**: a gold gear in the top-right corner of the slot, and optionally a glowing gold frame, flag items used by at least one recipe (according to the tooltip filters).
- **Minimap button**: left-click opens the window, right-click opens the settings, drag to move it. UsedIn also appears in the minimap addon menu.
- **Languages**: English, French, German and Spanish, following the client language.
- **Welcome and what's new**: on first launch, a window introduces the addon. After an update, it lists the changes. `/usedin welcome` and `/usedin news` open it again.
- **`/usedin options`** opens the settings (also under Esc > Options > AddOns > UsedIn).

## Settings

| Section | Option | Effect |
|---|---|---|
| Tooltip | Recipes in item tooltips | Turns the "Used in" section on or off |
| | Number of recipes shown | Lines before "… and N more" |
| | Only my professions | Hides recipes from professions the character doesn't have |
| | Only learned recipes | Hides recipes not learned yet |
| | Include all my characters | The two filters above apply to every character on the account |
| Display (tooltip and search) | My recipes first | Recipes the active character knows come first (greyed out with "Only learned recipes", where every recipe shown is already known) |
| | Show who can craft it | Check mark and names of the characters who know the recipe |
| | Color by skill level | Recipe level in orange, yellow, green or grey depending on the character's skill |
| Bags | Gold gear icon | Gear on bag items used by a recipe |
| | Gold glow frame | Glowing gold border around the slot (off by default) |
| | Preview | A sample slot that updates as you check the options |
| Reagent protection | Warn on useful reagents | Warning and buyback offer when you destroy or sell a reagent you still need |
| | Lock: prevent destroying | A locked item cannot be destroyed (on by default) |
| | Lock: buy back if sold | A locked item sold to a vendor is bought back right away (on by default) |
| | Lock: auction house warning | Warning when you put a locked item up for auction, with the option to remove it (on by default) |
| | Lock: warn when trading | Warning when you put a locked item in the trade window, with the option to remove it (on by default) |
| | Lock shortcut in bags | Key + left-click on a bag item to lock or unlock it |
| | Lock key | Alt (default), Ctrl, Shift or a combination. Ctrl and Shift clash with the dressing room and links |
| Wished items | Wish shortcut in bags | Key + left-click on a bag item to add it to your wishes or remove it |
| | Wish key | Alt+Shift (default). If it matches the lock key, the lock wins |
| Mail and sharing | Mail panel | Shows or hides the panel next to the mailbox (on by default) |
| | Share with my guild | Exchanges profiles with guild members who have UsedIn (on by default) |
| | Share with my friends | Same with online friends, Battle.net included (on by default) |
| Other | Minimap button | Shows or hides the button |

The three filters apply to the tooltip and the bag markers. The search window has its own filters: they start unchecked (all my characters counted) each time it opens, and never change the settings.

Hover an option in the game to read what it does.

For "learned recipes" to work, open each profession window once on each character. UsedIn reads the list of learned recipes there and saves it.

## Data

- `Data.lua` holds the 2,509 recipes of the Forever client (build 1.60.1.71139), including Forever additions, enchants and poisons. They come from [SkillUp Forever](https://github.com/cjber/skillup-forever) (GPL-3.0), which extracts them from the game files.
- Each recipe's level takes the game's difficulty color (red, orange, yellow, green, grey) based on the character's skill.
- If a recipe is missing, UsedIn adds it when you open the matching profession window.
- In dungeons, Forever hides some tooltip data from addons. The "Used in" section may not show then; `/usedin` still works.
- Vendor names and positions (`Npcs.lua`, `Locales/Npcs_*.lua`) come from [QuestieDB](https://github.com/Questie/QuestieDB) (GPL-3.0). Vendors missing from QuestieDB show with their zone only. The list of reagents sold by vendors (`VendorItems.lua`) also comes from QuestieDB.
- Learning sources and required skill (`Sources.lua`, 2,195 recipes) come from [WhatsTraining](https://github.com/fusionpit/WhatsTraining) (MIT license). The game files give 1 as required skill for many recipes learned from an item: UsedIn uses the WhatsTraining level instead, or shows no level when it has none.

To update the data: `python3 tools/gen_data.py <skillup-forever Data folder> Data.lua`, `python3 tools/gen_sources.py <WhatsTraining folder> Sources.lua`, then `python3 tools/gen_npcs.py <QuestieDB folder> Sources.lua .` and `python3 tools/gen_vendor_items.py <QuestieDB folder> Data.lua .` (requires `pip install lupa`).

## Troubleshooting

These commands only print in your own chat window. They send nothing to other players.

| Command | Use it when |
|---|---|
| `/usedin mail` | One of your characters doesn't show in the mail panel. Lists your other characters with their faction, realm and wished items, and says why one is hidden. |
| `/usedin profs` | A profession is missing or wrong. Lists the professions the game reports and those UsedIn saved. Paste the output in your bug report. |

## Installation

1. Close the game.
2. Copy the `UsedIn` folder (the one containing `UsedIn.toc`) into the Forever AddOns folder. The folder must be named exactly `UsedIn`, like the `.toc` file: if you download the GitHub repository, rename `usedIn` or `usedIn-main` to `UsedIn`.
   - Windows: `C:\Program Files (x86)\World of Warcraft\_forever_\Interface\AddOns\`
   - macOS: `/Applications/World of Warcraft/_forever_/Interface/AddOns/`

   The exact subfolder name (`_forever_`) may differ: it is the one containing `Wow.exe` or `World of Warcraft.app` for Forever. Create `Interface` and `AddOns` if they don't exist.
3. Start the game. On the character select screen, click **AddOns** and check that UsedIn is enabled.
4. If UsedIn is marked "Out of date", tick "Load out of date AddOns". The expected interface number is 16001. To check the client's:

   ```
   /dump select(4, GetBuildInfo())
   ```

## Structure

| File | Role |
|---|---|
| `UsedIn.toc` | Addon declaration for the game |
| `Locale.lua` | Texts in English (default), French, German and Spanish, picked from the client language |
| `Data.lua` | Recipe database (generated) |
| `Sources.lua` | Where to learn each recipe (generated) |
| `Npcs.lua`, `Locales/` | Vendor names and positions (generated) |
| `VendorItems.lua` | Reagents sold by NPC vendors, left out of the suggestions (generated) |
| `Core.lua` | Reagent → recipes index, profession reading, filters, `/usedin` |
| `Learn.lua` | "Where to learn" section |
| `Tooltip.lua` | Tooltip section |
| `Bags.lua` | Marker on bag items |
| `Protect.lua` | Warnings, locking and buyback |
| `Wishes.lua` | Wished items |
| `Comm.lua` | Profile sharing through addon messages |
| `Mail.lua` | Mail panel |
| `Home.lua` | Search window home screen |
| `UI.lua` | Search window, item card and tabs |
| `Minimap.lua` | Minimap button |
| `Options.lua` | Settings panel |
| `Changelog.lua` | Welcome text and list of changes per version |
| `Welcome.lua` | Welcome and "What's new" window |
| `tools/gen_data.py` | Regenerates `Data.lua` |
| `tools/gen_sources.py` | Regenerates `Sources.lua` |
| `tools/gen_npcs.py` | Regenerates `Npcs.lua` and `Locales/` |
| `tools/gen_vendor_items.py` | Regenerates `VendorItems.lua` |

No external dependency: the Forever client already provides what is needed (settings panel, tooltips).

## License

GPL-3.0 (see `LICENSE`). Recipe data comes from [SkillUp Forever](https://github.com/cjber/skillup-forever), also GPL-3.0. Learning sources come from [WhatsTraining](https://github.com/fusionpit/WhatsTraining), MIT license (Copyright (c) 2019), compatible with GPL-3.0. NPC data comes from [QuestieDB](https://github.com/Questie/QuestieDB), which the Questie team allows to be reused under GPL-3.0. The full MIT text ships in `LICENSES/WhatsTraining-MIT.txt`, and `CREDITS.md` lists every source inside the addon package.
