# Holler Scholar

A World of Warcraft Forever addon for editing, saving, and reposting Trade messages with item and profession links intact.

Install the `TradeReplay` folder under `Interface/AddOns` and reload the game. Holler Scholar keeps that folder name so your existing Trade Replay saved ads carry over. Use **Send Again** beside chat to resend your last Trade message. Left-click the minimap button to edit saved ads, or right-click to choose an ad to send directly. Use **Copy Ad** and **Paste Ad** for linked text.

## Development roadmap

```mermaid
flowchart TD
    A["M0 · Preserve the Trade workflow"] --> B["M1 · Name posts and choose destinations"]
    B --> C["M2 · Fill in reusable templates"]
    B --> D["M3 · Organize posts and recover drafts"]
    C --> E["M4 · Share templates with other players"]
    D --> E
    E --> F["M5 · Validate in WoW and publish a release"]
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

### M5 · Release validation

- Pass the Lua regression suite. In WoW Forever, verify editor layout, cursor placement, mouse selection, minimap clicks, and live sending to each supported destination.
- Package only addon files, confirm a clean install and upgrade from Trade Replay, then tag the release and publish release notes.

## Tests

Run from the repository root with Lua 5.1:

```sh
lua5.1 tests/run.lua
```

With `uv` on Windows:

```powershell
uv run --no-project --with lupa python -c "from lupa.lua51 import LuaRuntime; LuaRuntime().execute(open('tests/run.lua', encoding='utf-8').read())"
```

The suite runs the installed addon's Lua against simulated WoW APIs. It can verify the content and destination passed to the send API. Client rendering, hardware-event acceptance, and live channel delivery need the in-game checks in M5.
