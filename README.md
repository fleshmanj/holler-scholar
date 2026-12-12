# Holler Scholar

A World of Warcraft Forever addon for saving and reusing Trade ads, guild announcements, group posts, event notices, and replies with item and profession links intact.

Install the `TradeReplay` folder under `Interface/AddOns` and reload the game. Holler Scholar keeps that folder name so your existing Trade Replay saved ads carry over. Use **Send Again** beside chat to resend your last Trade message. Left-click the minimap button for the Dispatch Board, or right-click to send from a compact menu. In the board, select a post to preview or pin it, and use **Manage Posts** to open the editor. Use **Copy Ad** and **Paste Ad** for linked text.

Use **New Post** for a blank draft. An optional **Post name** appears in the sidebar and quick-send menu. Search matches both post names and message text, including the visible names of linked items.

- Set **Category** to organize a post on the Dispatch Board. Set **To** separately to choose where the post sends. Existing ads default to Trade. Public channel numbers are looked up at send time. Whisper posts prompt for a recipient.
- Add fields such as `{roles needed}` or `{start time}` in a message. **Fill & Send** opens the fields and a live preview.
- Use **Duplicate** to start a new draft based on the current post. Unsaved changes to saved posts are restored when reopened. A card's tooltip shows the last confirmed send when WoW reports a matching message.
- Open **Share** to copy a template code, or paste a code and select **Preview Import** before saving it.
- Open **Settings** to browse 21 palettes. Each shows three swatches for the main surface, secondary panels and controls, and selection accents. Choose from the original three, 15 color-wheel palettes, or WoW Classic, Modern, and Dark Mode. Changes apply immediately and are saved per character. **Reset palette** restores Dispatch Teal.

## Chat-use notice

Holler Scholar sends one message when you choose to send or resend a post. It never posts on a timer. Follow Blizzard’s chat and advertising rules, use the appropriate channel, and avoid repetitive posting.

[Blizzard’s In-Game Advertising rules](https://us.support.blizzard.com/en/help/article/187406) · [Blizzard’s UI Add-On Development Policy](https://eu.forums.blizzard.com/en/wow/t/wow-user-interface-add-on-development-policy/1642/1)

## Development roadmap

```mermaid
flowchart TD
    A["M0 · Preserve the Trade workflow"] --> B["M1 · Name posts and choose destinations"]
    B --> C["M2 · Fill in reusable templates"]
    B --> D["M3 · Organize posts and recover drafts"]
    C --> E["M4 · Share templates with other players"]
    D --> E
    A --> F["M5 · Add selectable color palettes"]
    E --> G["M6 · Validate in WoW and publish a release"]
    F --> G
```

### M0 · Baseline

- Keep the editor, minimap menu, and one-click Trade resend working with existing character data.
- Exercise saved-ad migration, item and profession links, capture, editor actions, and send routing with Lua tests. Record the checks that require the WoW client.

### M1 · Named posts and destinations

- Give each post a title and an explicit destination. Start with Trade, Guild, Party, Raid, and available public channels. Show the destination on every send action.
- Migrate existing posts to Trade. Resolve channel membership and current channel numbers at send time. Keep the post and show a reason if the destination is unavailable.
- Test a crafter's Trade ad, a guild recruitment post, and a raid announcement. Test that a recycled channel number cannot route a post to the wrong channel.

### M2 · Fillable templates

- Support fields such as `{roles}`, `{time}`, and `{price}` with a rendered preview. Require values for unresolved fields before sending.
- Preserve item and profession hyperlinks through template expansion. Test repeated fields, missing values, long text, and characters such as percent signs.

### M3 · Library and draft recovery

- Add favorites, search, and duplicate. Recover unsaved edits after switching posts or reopening the editor.
- Show when each post was last confirmed sent. Test draft isolation, ordering, and recovery across reloads.

### M4 · Template sharing

- Export and import selected templates as text for guild officers and event organizers. Preview the imported title, destination, and body before saving.
- Test round trips, duplicates, unsupported versions, and malformed imports. Imported posts require a user action to send.

### M5 · Selectable color palettes

- Add a **Color palette** selector to Holler Scholar's settings. Offer the current Dispatch teal, a warm bronze palette, and a high-contrast palette.
- Preview and apply the selection immediately across the Dispatch Board, editor, and settings. Persist the selection per character across reloads and include a reset to the default.
- Keep text, links, selected rows, disabled actions, and destination labels legible in each palette. Preserve post content and WoW's link colors when switching.
- Test preset selection, reset, persistence, and fallback for older saved data. Inspect all palettes in the live client.

### M6 · Release validation

- Pass the Lua regression suite. In WoW Forever, verify editor layout, cursor placement, mouse selection, minimap clicks, and live sending to each supported destination.
- Package only addon files, confirm a clean install and upgrade from Trade Replay, then tag the release and publish release notes.

Implementation for M0–M5 is in the 2.0 build. The Lua suite covers destination resolution, template expansion, drafts, sharing, palette settings, and the original Trade workflow. Full live-channel delivery is the remaining stable-release gate.

## Tests

Run from the repository root with Lua 5.1:

```sh
lua5.1 tests/run.lua
```

With `uv` on Windows:

```powershell
uv run --no-project --with lupa python -c "from lupa.lua51 import LuaRuntime; LuaRuntime().execute(open('tests/run.lua', encoding='utf-8').read())"
```

The suite runs the installed addon's Lua against simulated WoW APIs. It can verify the content and destination passed to the send API. Client rendering, hardware-event acceptance, and live channel delivery need the in-game checks in M6.
