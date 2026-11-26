# dev-setup

Sets up a new Windows machine for Java development: Git, JDK 21 (Temurin), MySQL, Maven, IntelliJ IDEA.

## On a new machine

1. Open **PowerShell as Administrator** (Start menu, type "PowerShell", right-click, *Run as administrator*).
2. Run:

   ```powershell
   irm https://raw.githubusercontent.com/YOUR-USERNAME/dev-setup/main/setup.ps1 | iex
   ```

3. When it finishes, open a **new** PowerShell window and check:

   ```powershell
   java -version; mvn -v; git --version
   ```

Running it again is safe: anything already installed is skipped.

## Changing what gets installed

- Add or remove winget package IDs in the `$Packages` list at the top of `setup.ps1`.
  Find IDs with `winget search <name>`.
- Put config files in `configs/` (see `configs/README.md`).
