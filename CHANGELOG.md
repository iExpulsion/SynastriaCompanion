# Changelog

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
