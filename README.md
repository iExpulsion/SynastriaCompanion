# Synastria Companion

![Synastria Companion: cleaner replacements for Synastria's own windows](docs/images/promo.svg)

Cleaner replacements for Synastria's own windows (WoW 3.3.5a), all in one window that matches
[Synastria Build Suite](https://github.com/iExpulsion/SynastriaBuildSuite): your perks, transmog, your warps, your attuned stats, the
attunable item search, the item affix manager, the auto loot filter, the resource bank, the item database and the leaderboards, plus your friends' attunes. When the game would open
one of its windows, Companion opens instead.

![The Synastria Companion window on Perks: the screens in the sidebar, perks by category and set with their ranks, and a Druid perk's details with an icon for each ability it can improve](docs/images/perks.png)

## Features

- **One Window:** every screen sits in one sidebar, grouped into Character, Attuning, Items and World, and a
  minimap button or a data bar like ElvUI's opens any of them.
- **Perks in One Place:** every perk by category with its limit, the effect at your rank and the next, set bonuses,
  options, and what the next rank takes and how far along you are.
- **Perk Loadouts:** save your active perks with their options and abilities by name, see what a loadout would change,
  and switch to it at an innkeeper. Your Misc perks stay the same on every character.
- **A Wardrobe for Transmog:** your character with a button for every slot, a searchable grid of models for each
  slot's appearances, item sets with their recolors, where you pick which pieces to put on, and looks saved for
  your whole account. Hovering any of them tries it on your character.
- **Every Warp on One Board:** all your warps by name and continent without scrolling, with your favorites on top. Click
  one to go, in combat too. The game's own world map gets a Warp button for the zone it shows.
- **No View Spells Needed:** screens that need the game's View spell cast it on the same click that opens them,
  so those spells can come off your action bars.
- **Live Filters:** searches and filters apply as you type, with no Search button, and no cap on results.
- **Sortable Tables:** click any column heading to sort by it, and again to reverse it.
- **Attuned Stats at a Glance:** every stat your attuned items give, with what this character actually gets.
- **Affix Priority by Drag and Drop:** drag affixes into order, search them by name or stat, and see each stat's
  share before you apply.
- **Easier Loot Rules:** a searchable list of conditions, item icons with tooltips, counters for the rule and
  condition limits, and changes that wait for Apply.
- **A Sorted Resource Bank:** materials by type, including the ones the game files as "Other", with what you carry
  next to what's stored.
- **Drop Chains:** follow an item to the creature that drops it, see the rest of that creature's loot, and step
  back.
- **Your Leaderboard Place:** every board in one list, with your rank highlighted and the speed buff times on top.
- **Friends' Attunes:** the attune counts of friends who use Companion, and item
  tooltips that say which of them still need that item.
- **The Game's Window When You Want It:** the **Game Window** button opens the game's own window for any screen.
- **Themes:** the flat Material look, Classic for the game's own frames and buttons, Cognac's painted gold
  frames on dark glass, or Material Glass, the Material look on see-through frosted glass.

## Installation

1. Download the latest release.
2. Extract the `SynastriaCompanion` folder into `World of Warcraft\Interface\AddOns`.
3. Restart the game, or log out to the character screen and back in.

## Getting Started

Open Synastria Companion with `/scomp`, the minimap button, or anything that would open one of the game's windows,
such as its View spells. Left-click the minimap button to open or close the window, or right-click it to pick a
screen. Drag it to move it around the minimap, or Shift-drag it to place it anywhere on screen. Drag the title bar to move the window, and `/scomp reset` puts it back at the top middle of the screen.
Companion is also a LibDataBroker launcher, so data bars like ElvUI's data texts can show it with the same
left and right clicks.

The server only sends your attuned stats when asked, so the first time you open **Attuned Stats** the same click
asks for them. Clicks can only ask out of combat.

## The Window

- **Sidebar:** the screens, under Character, Attuning, Items and World. Companion remembers the last one you used.
  A narrow window shows only their icons, so the screens get more room; hover an icon for its name. The arrow at the
  bottom switches between names and icons at any size, and Companion keeps your choice.
- **Resizing:** drag the window's bottom right corner to see more at once, and right-click the corner for the usual
  size. Every screen fills the size you pick, and rearranges itself as the window narrows: tables keep their most
  useful columns, filters and buttons without room move behind **Filters**, **Options** or **More**, and in a small
  window the screens with two halves, like Perks and Auto Loot, show one at a time with a switch on top. Transmog,
  which starts out larger, keeps a size of its own.
- **Title Bar:** **Theme** switches between Material, Classic, Cognac and Material Glass, after a reload;
  Companion offers to reload for you. **Window** opens the settings below. **Game Window** closes Companion and opens
  the game's own window for the screen you're on. **Close** closes it.
- **Window Settings:** set the window by numbers; they follow along as you drag it.
  - **Anchor** picks the point of the window that stays put when its size changes, and **X** and **Y** count from the
    same point of the screen.
  - **Width** and **Height** go from 560 by 600 up to your screen's room.
  - **Scale** makes the window and its popups bigger or smaller, for large screens or bigger text.
  - **Snap to Pixels** keeps borders crisp; turn it off to match your UI scale exactly.
  - **Lock Window** stops the window from being dragged or resized by mistake.
  - **Reset** puts back the usual position, size and scale.
- **Footer:** counts sit at the bottom left, and the bottom right shows what clicking a row does.

### Perks

Your perks by category, as the game lists them, with how many each category allows on the right. Perks in a set are
grouped under its name, with how many of them count toward its bonuses; hover the name to see the bonuses. Each perk
shows its rank, or **Max** once it's fully ranked, and **Active** marks the active ones. Click a category to collapse it, and again to open it.
**All** and **Active** switch between every perk and only the active ones, and the search narrows by name.

**Tasks** lists what your active perks are working toward, grouped by kind of task, with your progress on
each. The group heading shows how many party members are on the same kind of task, since they help it along.

Click a perk for its details: the effect at your rank and the next one, how it works with other perks, its set and
which set bonuses are active, the ability it improves, its options, and **How to Unlock** or **How to Upgrade** with
your progress. For a Druid's "Master of" perks, which improve one ability you pick, click an icon to choose
the ability, or right-click to clear the choice. The Beastmaster Hunter set's perks show your pet's aspects the same
way: click one to turn it on or off, for the kinds of beast you've tamed.
Options, abilities and pet aspects change anywhere.

Perks are activated and deactivated at an innkeeper, as in the game: talk to one and pick **Manage Perks**, and
the **Activate** button (or a right-click on the perk) works until you close the window. The View Perks spell opens the
screen to look only. Opening [Synastria Build Suite](https://github.com/iExpulsion/SynastriaBuildSuite) from the
innkeeper keeps Companion out of its way, and builds still apply.

**Loadouts**, at the top right, saves your active perks with their options and abilities under a name, for this
character. A Hunter's pet aspects are saved too while the Beastmaster Hunter set allows any, and change along with the
perks. Pick a loadout to see every change it would make, then click **Load**. Options and abilities change
anywhere, and the perks themselves at an innkeeper. The menu shows the name of the loadout your perks match.

Misc perks aren't part of a loadout. They're kept in **Shared Perks**, one list for every character that each loadout
applies too. Saving a loadout adds any Misc perks and options the list doesn't have yet, on or off, so a class's own
perks, like a Shaman's Automatic Totems, join it the first time you save on that class. Until then they're left alone.
Pick Shared Perks in the menu for a checklist of the Misc perks this character can use: check one to keep it on for
every character, uncheck it to keep it off, then click **Load** to bring this character in line. **Not Chosen** marks a
perk that's left as it is. For a perk's options, set them in its details and click **Update Shared**, or click
**Use Current** to take all of this character's Misc perks and options at once. If you also use Synastria Build Suite,
both addons use the same Shared Perks.

### Transmog

![Transmog: your character with a button per slot, and a page of appearances shown on your character](docs/images/transmog.png)

Laid out like the retail wardrobe, in a larger window than the other screens (it shrinks to fit smaller screens).
Along the top: pick one of your ten transmog looks from **Look** (**Active**
marks the one you're wearing), rename it, and **Activate** it. **Auto Activate on Spec**, above your character,
chooses the specs that switch it on automatically.

In a narrower window, **Filters** holds the filters and **More** has Import and Export. In a small one, **Character**
and **Appearances** switch between the two halves of the screen, and clicking a slot takes you to its appearances.

Your character stands on the left, wearing the look, with a button for each slot around it and a small enchant
visual button under each weapon. A slot can keep your **Equipped Look**, be **Hidden**, or show any item you've
attuned or acquired; a red slot holds an item you haven't, which won't apply, and a cross marks a hidden one. Drag your character to turn it
around. Under it, **Naked** shows only what you're trying, with nothing else on, and **Show Background** puts your
race's background behind your character.

Click a slot to see its appearances under **Items**: a page of twelve models as big as the game's own, each
wearing one appearance, framed on that slot. What the slot is set to now shows under them. There's a type filter (armor type or weapon type) and a search, the arrows or the mouse wheel turn the page,
and **Show Duplicates** also lists items that look the same as one already listed. Hovering an appearance tries it
on your character; click one to choose it. Right-click a slot to go back to your equipped look.

The **Sets** tab lists the game's item sets, from dungeon and tier sets to PvP gear, and **Matching Gear**: armor
made to be worn together that the game lists in no set, like the Thistlefur and Abjurer's outfits. Filter them to
your class, armor type and kind, or show everything, with a search. **Pieces** shows how many of a set's pieces you can use, counting any item you have
with the same look as a piece (the set's tooltip names it), and hovering a set tries it
all on the preview. A set's recolors, like the Sanctified tier pieces, the 10- and 25-player versions and each
arena season's version, are grouped under it: its row shows the version you have the most of, and clicking it
lists every version. Click a set (or a version) to choose it: its pieces show beside the list, the ones you've
attuned or acquired checked, and your character wears the checked ones. Uncheck any you don't want, then **Put On
Selected** puts them on the look; the slots it doesn't cover keep what they had, and the footer says how many
pieces were left out.

The **Saved** tab keeps looks for every character on your account, beyond the ten each character has. Type a name
and click **Save This Look** (a blank name uses the look's own; saving under a name you already have updates it).
Saved looks show as a page of models by name, each your character wearing the whole look, with how many of its
items you can use under it. Hovering one also tries it on your character, clicking one loads it into the selected
look, and right-clicking one deletes it.

**Activate** wears the look, or turns transmog off when it's already the active one, and **Import** and **Export**
beside it share a look as text. Along the bottom, **Use Equipped** fills every slot from what you're wearing and
**Reset** clears it. Every change saves at once.

### Warp

Every warp by name on one board, grouped by continent. An icon's border shows how far you've learned the warp: green for
Learned, blue for Mastered, purple for Attuned, and gray for the ones you haven't learned yet. Click a warp to go there.
It uses the warp's usual landing spot, or your own mark if you've set one.

Search fades every warp that doesn't match. Right-click a warp to make it a favorite: favorites stay in a row above the
board, on every character. **Mark** makes where you stand the landing spot for a zone whose warp you've mastered.

**World Map Button** adds a button at the bottom of the game's world map that warps to the zone it shows, if you've
learned that warp. In a dungeon or raid, it takes you to the zone outside. It stays hidden while ScootsWarpMap is on,
since that addon has a button of its own.

### Attuned Stats

One table of every stat your attuned items give, grouped like a character sheet: Attributes, Physical, Spell,
Shared Ratings, Defense, Regeneration and Resistances. **Total** is what this character actually gets, made up of
Misc, your armor type and Weapon. **Inactive** counts attuned gear this character can't use. Hover a column heading
for what it counts, and sort by any column to see your biggest bonuses first.

**Refresh** asks the server for the latest numbers. The footer shows how long ago they were updated.

Above the table, how many items you've attuned on the account and on this character, with how many reached
Titanforged, Warforged and Lightforged. These show as soon as the screen opens and update as you attune.

![Attuned Stats: attributes, physical and spell stats with Total, Misc, Plate, Weapon and Inactive columns](docs/images/attuned-stats.png)

### Attunable Items

![Attunable Items: filters across the top, every attunable item in a sortable table, and the Advanced Filters drawer open on the right](docs/images/attunable-items.png)

The attune search, rebuilt. Every result is shown (the game's window stops at 500), and the filters apply as you
type. It has the game's filters: the mode (Attunable or Attuned, for this character or the account, or All), class
for multi-class characters, rarity, slot, Mythic, Affix, more than five sources, required level, item level and
zone. The zone list starts with **Current Zone** for the zone you're in.

**Advanced** opens a drawer beside the window with filters the game's window doesn't have. They apply only while
the drawer is open, and the button shows how many are set; close it and you're back to the game's filters, with
your advanced choices kept for next time.

- **Affix:** items with affixes you haven't attuned yet, or every item that can roll one affix you still need, such
  as "of the Bear".
- **Affix Forge:** whether affixes count as attuned at the base level, Titanforged, Warforged or Lightforged.
- **Attunement:** Not Attuned, Attuned, or the best forge level reached (TF, WF, LF). Pick several to combine them.
  The mode follows: an attuned level switches Attunable (Char) to Attuned (Char), and mixing in Not Attuned
  switches to All.
- **Bind:** Bind on Pickup, Bind on Equip or Bind on Account. Pick several to combine them.
- **Source:** items that drop in the open world, dungeons or raids, quest rewards, crafted items, or items sold by
  a vendor. Pick several to combine them.
- **Expansion:** Classic, The Burning Crusade or Wrath of the Lich King, from the zones the item comes from (or
  its required level when none is known). Vendors don't count, since old zones sell gear from every expansion.
  Synastria's own Mythic items drop everywhere, so they go by the expansion the game marks them with.

Source and Expansion read every item's sources the first time you use them, which takes a few seconds.

The table sorts by item, slot, item level, required level or sources. While Advanced is open, an **Affixes**
column shows how many of an item's affixes you've attuned at the Affix Forge level, such as 3/32 (a dash for items
without affixes); sorting it puts the most left to attune first. In the modes that list attuned items, a **Forge** column shows
each item's forge level in the game's colors. The footer shows the attuned share of everything your filters match.

Click an item to open it in the Item Database, or Shift-click it to link it.

### Affix Manager

![Affix Manager: the spec's priority order on the left, and every affix with a stat filter and search on the right](docs/images/affix-manager.png)

The game's Item Affix Manager. When an item has more than one of its affixes attuned, the first one in this order
is the one that's active. The order belongs to your talent spec and holds up to 16 affixes.

Your spec's order is on the left, most wanted first. Drag an affix up or down to move it, and click its **X** or
right-click it to take it out. **Load Preset** fills the order with one of the game's defaults: Strength DPS,
Agility DPS, Tank or Caster. On the right is every affix: search by name or stat, or pick stats to see only the
affixes that give them. With one stat picked, the affixes giving the most of it come first, with their share. Click
an affix to add it to the end of the order. Hover any affix for its stats and each stat's share of the item's affix
budget.

Changes wait for **Apply**, which needs an innkeeper nearby; the footer says whether the server took them. **Reset**
goes back to your spec's order. **Export** gives the order as the game's string, to share or to paste into another
spec with **Import**; the game's own window and Synastria Build Suite read it too. Switching specs shows the new
spec's order, and any changes you haven't applied stay, so you can apply them there.

### Auto Loot

The game's loot filter. The rules are on the left, in the order they're checked: the first rule that matches an
item decides what happens to it. Drag a rule up or down the list to change when it's checked. Select a rule to edit
it on the right: its name, whether it's on, what has to match
(all conditions, any of them, or the first and any other), what to do with the item, and its conditions. Counters
show how close you are to the limits of 32 rules and 8 conditions per rule.

Pick a condition from a searchable list, with a description on hover. Each value gets the control that fits it: yes
or no, a number, one or several choices, an item search, or a zone. Items show their icon and tooltip, and **+**
copies a condition. Drag a condition by the dots on its left to change the order, which matters when the rule matches
the first condition and any other.

Changes wait for **Apply**, and **Discard** throws them away. Turning a rule on or off saves at once when nothing
else is waiting. Sharing uses the game's own share strings, so filters other players post still work: **Import**
under the list adds a shared rule, **Export** above a rule copies it, and **Import Filter** and **Export Filter** in
the **Templates** menu at the bottom cover the whole filter. **Reset to Default** asks for a second click.

**Templates** saves filters and rules for all your characters, so you can switch setups without rebuilding them. Save
the whole filter (every rule and option) as a template, such as one for leveling and one for raids, and load it to
replace the filter in the editor. Save a single rule, like one that skips junk, and add it to any filter. Loaded
templates wait for **Apply** like any other change, so **Discard** takes one back. **Manage** renames and
deletes them. If Synastria Build Suite's Hunt Gear adds rules to your filter, sync it again after loading a filter.

![Auto Loot: the rule list with each rule's action, and the selected rule's match setting and item conditions](docs/images/auto-loot.png)

**Options** holds the Auto Loot switch and what it covers: what you loot from, gathering, and what happens to looted
items. Hover an option for what it does. Like turning a rule on or off, options save at once when nothing else is
waiting.

![Auto Loot options: the Auto Loot switch, then Loot From, Gathering and Items checkboxes](docs/images/auto-loot-options.png)

### Resource Bank

The type list on the left starts with All and Recently Looted, then every type with how many materials it holds,
in Gathering, Crafting, Reagents and Other sections. Click one to show just that type. Materials the game files as
"Other", such as pigments, vials, orbs and venom sacs, are sorted into the type they're used with.

The table shows how many of each material are in the bank, in your bags and recently looted. Click a material to
withdraw a stack, right-click it to deposit every stack you carry, or click **Deposit All**. The list updates as the
bank changes.

![Resource Bank: material types by section on the left, and the materials with In Bank, In Bags and Looted counts](docs/images/resource-bank.png)

### Item Database

The game's loot database. Search every item, then click one to see where it comes from: a table of its sources with
their type, zone, drop chance and drops per 1000. Quests for the other faction are left out. Right-click a source to
track it on the map.

Click a creature or container to see everything it drops, or click **Target's Loot** for your target's. **Still to
Attune** narrows that list to what you haven't attuned. **Back** steps through everything you opened, so you can
follow a drop chain and return. **Options** opens the game's loot database settings, such as Alt-click to open
items and source lines in tooltips.

![Item Database: a search for "hammer" with each item's type, item level and attune status](docs/images/item-database.png)

### Friends

Friends who also use Companion share their attune counts, whispered to each other: items attuned on their
account and on their character, and how many are Titanforged, Warforged and Lightforged. The list shows who's
online first. Each player gets one row however many characters they play, shown as the one they're on (or played
last), with the others in the tooltip; your own characters share the You row. **Refresh** asks everyone online
again; right-click a player to forget them.

Hover an item in your bags, bank or guild bank that anyone could attune and its tooltip lists which of your friends still need it: not
attuned at all, or attuned but not this variant. It's handy for deciding who gets a drop or a Bind on Equip item.
While it asks, the tooltip says **Asking Friends...**; answers appear as they come in, and **Asked 3 Friends** shows
once everyone has been asked. Only friends whose Companion has shared with you are asked, and you can leave
someone out by unticking them in the **Ask** column on the Friends screen (they still see your attunes and can
ask you). Only items you could
give away ask: soulbound, account bound and quest items are left
out unless they're still in their loot trade window, and so are items you don't hold (chat links, vendors, loot,
worn gear).

Sharing is on by default and covers only your attune counts and whether you need an item. Untick **Share My
Attunes** (or type `/scomp share`) to stop; you still see what others share. Untick **Ask Who Needs Items** (or
type `/scomp ask`) to stop your tooltips asking who needs an item; you keep sharing, and others can still ask you.

### Leaderboards

Every board in one list: the general boards, then dungeons and raids by expansion (WotLK, TBC, Classic and their
Mythic versions), then prestiged runs. Click an expansion to open its boards.

Each board shows its ranks with the player, their account, the score (a count, a time or a percentage) and, on
boards that have one, the date. Your own place is highlighted and scrolled into view, and the times for the speed
buff show at the top. **Refresh** asks for a board again; the server answers at most once a minute per board.

![Leaderboards: the board list by category, and the Fastest Prestige board's ranked players and scores](docs/images/leaderboards.png)

## Commands

`/companion` works everywhere `/scomp` does.

| Command | Does |
|---|---|
| `/scomp` | Opens or closes the window |
| `/scomp perks` | Opens Perks |
| `/scomp transmog` | Opens Transmog (also `tmog`) |
| `/scomp warp` | Opens Warp |
| `/scomp attuned` | Opens Attuned Stats (also `stats`) |
| `/scomp attunable` | Opens Attunable Items |
| `/scomp affixes` | Opens the Affix Manager (also `affix`) |
| `/scomp lootfilter` | Opens Auto Loot (also `autoloot`) |
| `/scomp bank` | Opens the Resource Bank |
| `/scomp lootdb` | Opens the Item Database (also `itemdb`) |
| `/scomp leaderboards` | Opens Leaderboards |
| `/scomp friends` | Opens Friends |
| `/scomp share` | Turns sharing your attunes with friends off or back on |
| `/scomp ask` | Turns item tooltips asking who needs the item off or back on |
| `/scomp minimap` | Hides or shows the minimap button |
| `/scomp minimap reset` | Puts the minimap button back on the minimap |
| `/scomp reset` | Moves the window back to the top middle of the screen |
| `/scomp theme <name>` | Switches the theme after a reload: `material`, `classic`, `cognac` or `materialglass` |
| `/scomp scale <percent>` | Sets the window size, from 50 to 300 (`/scomp scale 150`) |
| `/scomp pixel` | Turns pixel snapping off or back on (see below) |
| `/scomp replace <screen> off` | Gives a screen back to the game's own window; `on` takes it back |

Companion's windows snap to whole screen pixels, so their borders stay crisp. At most UI scales that makes the
window a little larger or smaller than the rest of your UI; `/scomp pixel` turns it off if you'd rather it matched
exactly. Sizes other than 100% snap only when they land on whole pixels, so their borders may blur slightly.

## For Addon Authors

Companion replaces the game's windows, including when another addon opens them with the game's functions
(`OpenResourceSummary()`, `OpenLootDb(itemID)` and the like). The Resource Bank waits one frame first: if your addon
opens the game's bank window to refresh it and closes or hides it again in the same frame, Companion stays out of
it. To open Companion's window on purpose, use its API. Look it up when you need it, since Companion may not be
installed:

```lua
local api = SynastriaCompanion and SynastriaCompanion.API
if api and api.Open and api.Open("bank") then
	-- Companion's window is open on the Resource Bank
else
	OpenResourceSummary()
end
```

| Call | Does |
|---|---|
| `API.Open(screen, ...)` | Opens the window on a screen, by its `/scomp` name (`"bank"`, `"lootdb"`, ...), and returns `true`; the rest goes to the screen as the game's open function would get it (an item ID for `"lootdb"`) |
| `API.Close()` | Closes the window |
| `API.IsShown()` | `true` while the window is open |
| `API.version` | 3; goes up when calls are added |

## Credits

Thanks to **Lulleh** for finding the cause of the window's drag lag.

## Support

Synastria Companion is free. If it saves you time, you can [sponsor its development](https://github.com/sponsors/iExpulsion).

## License

Synastria Companion's code is released under the [MIT License](LICENSE). The Cognac art in
`SynastriaCompanion/UI/Skins/Cognac` is from [AttuneNext](https://github.com/speedyrulz/AttuneNext) and isn't
covered by it. `SynastriaCompanion/Libs` holds LibStub (public domain), LibDataBroker-1.1 (by Tekkub,
with no license stated) and CallbackHandler-1.0 (from Ace3, under its own BSD-style license, included next to it).
