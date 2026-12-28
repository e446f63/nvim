# AGENTS.md

This repo contains two Neovim configurations that share a config directory.

## Working Model

- The active branch for day-to-day config work is `main`.
- The old single-file customized fork should live on `og-custom-kickstart`.
- A pristine upstream reference branch should live on `vendor/kickstart`.
- `vendor/kickstart` is read-only reference state. Do not customize it.

## Configuration Entry Points

- `nvim` loads `init.lua`, the lightweight default for everyday editing and
  SSH sessions. Keep it portable as a single file. It uses native `vim.pack`
  and `nvim-pack-lock.json` for Which-Key and Markdown table rendering.
- `nvim -u ~/.config/nvim/full-init.lua` loads the modular Kickstart-derived
  development environment. It uses `lazy.nvim` and `lazy-lock.json` for
  plugins, including LSP tooling, completion and machine-specific integrations.

Choose the entry point and lockfile that match the requested workflow.
The two configurations manage shared plugins independently.

## Remote Editing and Windows Sync

- `:connect ssh://host` copies the local config directory to the remote
  `nvim-remote` profile. Remote Neovim starts from `init.lua` without the
  local `-u` argument. Keep full-config imports out of the default startup path.
- Both entry points load `lua/scripts/windows-init-sync.lua` on WSL. Only
  saving the primary `stdpath('config')/init.lua` should copy it to Windows.
  Keep the exact path check and the `nvim-remote` guard. Windows receives only
  `init.lua`, so the sync helper must remain optional there.

## Upstream Policy

Do **not** blindly merge upstream Kickstart into the active config branch.

When the user asks to compare the current config with upstream, evaluate
upstream changes, or identify upstream changes worth incorporating, the first
action must be to fetch upstream and fast-forward `vendor/kickstart` so it
exactly matches `upstream/master`. Verify that both refs resolve to the same
commit before beginning the comparison.

If the user's request also contains an instruction that conflicts with updating
the branch, such as "make no changes," do not skip the update or use another
source as a substitute. Remind the user that the upstream-review workflow
requires fast-forwarding `vendor/kickstart`, and ask for confirmation before
proceeding.

Upstream Kickstart's `init.lua` maps primarily to `full-init.lua`,
`lua/plugins/*`, `lua/lsp/config.lua` and `lua/local/plugins/*`. Evaluate
changes to the lightweight `init.lua` separately when they serve its workflow.

Because of that, upstream updates should be handled as:

1. fetch/update `vendor/kickstart`
2. review upstream changes by subsystem
3. map them through `doc/UPSTREAM_MAPPING.md`
4. report upstream changes and `main` mappings to user for review
5. manually port relevant changes into `main` once agreed upon

Summary rule:

- use upstream to answer: "what changed?"
- use this repo's modular structure to answer: "where should that change live here?"

## Editing Expectations

- Prefer guidance-first collaboration for risky or architectural changes.
- Do not make user config edits without clear user intent to have files changed.
- If a user asks for explanation or review, do not silently patch files.
- Keep machine-specific logic isolated under `lua/local/plugins/*`.

## Validation Priorities

Check the affected entry point. Test both when changing shared behavior.

### Lightweight default (`nvim`)

- Check startup without loading Lazy or the full plugin suite.
- Check Which-Key and the `vim.pack` review window with `:packupdate ++offline`.
- Check the directory sidebar and Markdown table wrapping after resizing.
- Confirm that Markdown rendering leaves the source and modified flag unchanged.
- For deployment changes, check SSH startup and Windows sync targeting,
  including saves of `full-init.lua` and unrelated nested `init.lua` files.

### Full development environment (`nvim -u ~/.config/nvim/full-init.lua`)

- startup
- `:Lazy`
- `:checkhealth`
- Lua config editing / `lua_ls`
- Blink completion
- OpenWRT workflow
- Treesitter / render-markdown
- Sidekick baseline behavior

## Troubleshooting Notes

- If an LSP suddenly fails after path moves, runtime reshuffles, or config-directory renames, inspect Mason wrapper scripts before assuming the Lua config is wrong.
- In particular, check `~/.local/share/nvim/mason/bin/*` launchers for stale absolute paths from older `stdpath('data')` locations.

## Key References

- `doc/UPSTREAM_MAPPING.md`: maps upstream Kickstart sections into this repo
