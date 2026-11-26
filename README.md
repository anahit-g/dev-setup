# dev-setup

Sets up a new Windows machine for Java development:

| App | Version |
|---|---|
| Git | latest |
| Java (Eclipse Temurin JDK) | latest release, looked up at run time; `JAVA_HOME` is set |
| Maven | latest stable release, looked up at run time; `MAVEN_HOME` is set |
| IntelliJ IDEA | latest |
| MySQL Server | 8.4 LTS, Windows service `MySQL`, port 3306, user `root` / password `root` |
| MySQL Workbench | latest |

The MySQL root/root login is for a local development machine only.

## On a new machine

1. Open **PowerShell as Administrator** (Start menu, type "PowerShell", right-click, *Run as administrator*).
2. Run:

   ```powershell
   irm https://raw.githubusercontent.com/anahit-g/dev-setup/main/setup.ps1 | iex
   ```

3. When it finishes, open a **new** PowerShell window and check:

   ```powershell
   java -version; mvn -v; git --version; mysql -u root -proot -e "SELECT VERSION();"
   ```

Running it again is safe: anything already installed is skipped.

## Changing what gets installed

- Add or remove winget package IDs in the `$Packages` list in `setup.ps1` (step 2).
  Find IDs with `winget search <name>`.
- Put config files in `configs/` (see `configs/README.md`).
