# dev-setup

Windows dev-machine bootstrap. Entry point is `setup.ps1`, run on a fresh machine via
`irm <raw GitHub URL> | iex` in an elevated Windows PowerShell 5.1, before Git exists.

Rules when editing `setup.ps1`:
- Must work in Windows PowerShell 5.1 (no `&&`, `??`, ternary). Keep it ASCII-only.
- Everything stays inside the top-level `& { ... }` block so `return` works under `iex`; never use `exit`.
- Must stay idempotent: check before installing, skip what exists.
- Prefer winget packages (verify IDs with `winget search`); add new ones to `$Packages`.
- Config files live in `configs/` and are copied in step 5. The repo is public: no secrets.
