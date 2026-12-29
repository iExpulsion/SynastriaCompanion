# Changelog

## 1.18.0

**Restart the game fully after updating.** A /reload doesn't load the new files, so the Warp screen would be missing.

### Warp

- **New Screen:** All your warps are on one board, by name and continent, with a border color for Learned, Mastered and
  Attuned. Click one to go there, in combat too, or search to find it.
- **Favorites:** Right-click a warp to keep it in a row above the board, on every character.
- **Mark:** Make where you stand the landing spot for a zone whose warp you've mastered.
- **World Map Button:** The game's world map has a Warp button at the bottom for the zone it shows. In a dungeon or raid,
  it takes you to the zone outside. You can turn it off on the Warp screen, and it stays hidden while ScootsWarpMap is on.

### Window

- **Resizing:** Drag the window's bottom right corner to make it any size, down to 560 by 600. Every screen fills the
  room and rearranges itself as the window narrows.
- **Larger to Start:** The window now opens at 1230 by 760 instead of 900 by 600, or smaller if your screen lacks the
  room. Drag the corner if you'd like it smaller. Transmog shares this size, so the window no longer changes when you
  open it.
- **Window Settings:** The new **Window** button in the title bar sets the anchor, position, size and scale by numbers,
  and **Lock Window** stops accidental dragging. Snap to Pixels moved here, and Scale replaces the Size menu.
- **Compact Sidebar:** The arrow at the bottom of the sidebar shrinks it to icons, giving the screens more room.
- **New Order:** The sidebar's screens are now grouped under Character, Attuning, Items and World.

### Auto Loot

- **Reorder Conditions:** Drag a condition by the dots on its left to move it. The order matters for rules that match the
  first condition and any other.

## 1.17.0

**Restart the game fully after updating.** A /reload doesn't load the new files, so loadouts and the ability icons
would be missing.

### Perk Loadouts

- **Loadouts:** The **Loadouts** menu at the top right of the Perks screen saves your active perks, with their options
  and abilities and a Hunter's pet aspects, under a name for this character. Pick one to see every change it would
  make, then click **Load**. Perks still need an innkeeper to activate; options and abilities change anywhere.
- **Shared Perks:** Misc perks aren't part of a loadout. They're kept in one list for all your characters, which every
  loadout applies too. Pick **Shared Perks** in the menu for a checklist: check a perk to keep it on, uncheck it to
  keep it off.
- **Class-Only Misc Perks:** Perks and options only some classes have, like a Shaman's Automatic Totems, are left alone
  until you've chosen them on a character that has them, and switching classes doesn't lose the choice.
- **With Build Suite:** If you also use Synastria Build Suite, both addons use the same Shared Perks. Companion's
  loadouts work fully without it.

### Perks

- **Druid Ability Icons:** The Druid perks that improve one ability you pick, like Master of Precision, show an icon for
  each ability. Click one to choose it, or right-click to clear the choice, without opening the game's picker.
- **Hunter Pet Aspects:** The Beastmaster Hunter set's perks show every pet aspect as an icon, with the ones you've
  chosen and how many your set bonuses allow. Click one to turn it on or off. Beasts you haven't tamed are dimmed.
- **Set Groups:** Perks in a set are listed together under the set's name, with how many count toward its bonuses.
  Hover the name to see the bonuses.
- **Easier to Scan:** Category counts and ranks line up on the right, an arrow shows whether a category is open, and
  fully ranked perks show a green **Max**.

## 1.16.0

### Perks

- **Max Rank Preview:** A perk's details now show what it does at its top rank, under the current and next ranks,
  so you can see where a perk ends up before you level it.

## 1.15.1

### Resource Bank

- **Bank Tracking Addons:** Addons that refresh the Resource Bank in the background no longer open Companion's
  window each time. Opening the bank yourself, from the game or another addon's button, still opens Companion.

### For Addon Authors

- **Open and Close:** `SynastriaCompanion.API.Open(screen)` opens Companion's window on a screen by its `/scomp` name,
  such as `"bank"` or `"lootdb"` (an item ID can follow), and returns `true` if it opened. `API.Close()` closes it.
  `API.version` is now 2.
- **Background Bank Refreshes:** Companion takes over the game's Resource Bank window one frame after it opens. If
  your addon opens it to refresh the data and closes or hides it again in the same frame, Companion stays out of it.

## 1.15.0

### Affix Manager

- **New Screen:** The game's Item Affix Manager has its own screen under Attunes, and its button on the game's
  Attuned window opens it again. Drag affixes into order, load one of the game's presets, search by name or stat
  with each stat's share, then press **Apply** near an innkeeper.
- **Export and Import:** Share an order or copy it to another spec with the same string the game's window uses.

### Resource Bank

- **Raw Materials First:** Within each type, raw materials come before what's made from them: ores before bars,
  cloth before bolts and pigments before inks.

### Updating

- **Restart the Game:** This update adds new files, so restart the game after installing it. A /reload alone
  leaves out the Affix Manager and the new Resource Bank order.

## 1.14.3

### Resource Bank

- **Inks:** Listed under Inscription instead of Engineering. Engineer's Ink stays in Engineering.
- **Jewelcrafting:** Cut gems, settings, wire and other jewelcrafting materials are listed under Gems.
- **Vellums:** Armor and weapon vellums are listed under Enchanting.
- **Rune Thread:** Listed under Cloth instead of Orbs & Runes.
- **Stormwind Seasoning Salts:** Listed under Cooking instead of Ores & Metals.

## 1.14.2

### Resource Bank

- **Greater Cosmic Essence:** Listed under Enchanting with the other essences, instead of Elemental.

## 1.14.1

### Themes

- **DragonUI:** Dropdowns are as big as the buttons beside them, and titles sit in the middle of the title band.

## 1.14.0

### Themes

- **DragonUI:** With DragonUI installed, the **Theme** menu in the title bar offers a DragonUI theme: metal-framed
  windows on rock, red buttons, and DragonUI's own dropdowns, checkboxes and scroll bars.
- **Cognac:** Scroll bars have a gold capsule for their thumb, and button labels sit centered on their plates.
- **A Missing Theme Stays Picked:** If a theme you picked comes from another addon, such as DragonUI, and that addon
  is off for a session, Companion draws its default theme meanwhile and goes back to yours once it's back. Hovering
  the **Theme** menu says so.
- **Themes from Other Addons:** Theme pack addons can add their own themes to the **Theme** menu.

### Menus

- **Grouped Menus:** Auto Loot's **Templates** menu lists filters under **Load Filter** and rules under **Add Rule**,
  then **Templates** and **Share**, without repeating those words on each item. Attunable Items' **Mode** menu groups
  its modes under **This Character** and **Account**, its **Slot** menu groups armor, jewelry, weapons and cosmetic
  slots, and Transmog's weapon filter groups one- and two-handed weapons. Closed dropdowns keep their full labels.
- **Menus Fit Their Choices:** Dropdown menus and the minimap button's menu grow to fit their longest choice instead
  of cutting it off.
- **Dropdown Tooltips:** Hovering a dropdown shows its choice in a tooltip only when the choice is cut off.

## 1.13.0

### Friends

- **Who to Ask:** The Friends screen has an **Ask** column. Untick a player to stop asking them who needs the items
  you hover; they still see your attunes and can ask you.
- **Fewer Addon Messages:** Companion now sends at most 30 addon messages a minute, well under the server's limit
  that all your addons share, so sharing attunes is much less likely to get your chat muted.
- **Who Gets Your Status:** Your attune counts go only to friends who use Companion, and new attunes reach them at
  most every five minutes. Friends without it are checked at most once a day, and a /reload no longer greets
  everyone again.
- **Friends Screen:** Opening Friends no longer asks everyone for their attunes. **Refresh** still does, and now
  reaches all your friends at once.
- **Who Needs This Item:** Once the tooltip has stayed on an item for a second, it asks all your online friends with
  Companion at once, and they answer right away, so their answers come in together instead of one friend at a time.

### Menus

- **Dropdowns:** A dropdown opened near the bottom of the screen now moves up to stay on screen, and very long ones
  open in columns.

### Tooltips

- **Shorter Tooltips:** Many tooltips and hints across the window are shorter and clearer.

## 1.12.4

### Fixes

- **UI Scale Addons:** With an addon that sets its own UI scale, such as DragonUI, Companion's windows came up at the
  wrong size after a login or reload until Snap to Pixels was toggled. They now follow the UI scale whenever it
  changes.
