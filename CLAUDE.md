# CLAUDE.md — tcoin

## Project Type
This is a **Roblox game project**.

## Language
- **Luau** (not Lua, not JavaScript, not TypeScript).
- Use Luau type annotations where helpful.

## File Suffixes
| Suffix | Roblox Class | Purpose |
|--------|--------------|---------|
| `.server.luau` | `Script` | Server-side code |
| `.client.luau` | `LocalScript` | Client-side code |
| `.luau` | `ModuleScript` | Shared modules (require'd by either side) |

## Project Sync (Rojo)
- Rojo maps the `src/` tree into Roblox services.
- `src/ServerScriptService/*` → `ServerScriptService`
- `src/ReplicatedStorage/*` → `ReplicatedStorage`
- `src/StarterPlayer/StarterPlayerScripts/*` → `StarterPlayer.StarterPlayerScripts`
- Etc. Place files according to where they should appear in the DataModel.

## Patterns
- **Client ↔ Server communication:** use `RemoteEvent` (fire-and-forget) and `RemoteFunction` (request/response) in `ReplicatedStorage`. Never trust client input — validate server-side.
- **Persistence:** use `DataStoreService` for player data. Wrap `:GetAsync`/`:SetAsync`/`:UpdateAsync` in `pcall` and handle throttling/retries. Prefer `:UpdateAsync` for read-modify-write.
- **Shared code:** put modules used by both client and server in `ReplicatedStorage`. Server-only modules go in `ServerScriptService` or `ServerStorage`.
- **Events over polling:** use `BindableEvent` / signals rather than `while wait()` loops.

## Conventions
- Server is authoritative for all gameplay state, currency, and inventory.
- Never expose secrets or admin checks to the client.
- Use `task.wait`, `task.spawn`, `task.defer` instead of the deprecated `wait`/`spawn`.
- Use `:Connect` carefully — disconnect signals to avoid leaks on player leave.

## Workflow
- Don't auto-commit. Wait for explicit instruction.
- When editing existing files, follow the surrounding Luau style.
- Don't introduce JavaScript/TypeScript tooling — this is a Roblox project, not a web project.
