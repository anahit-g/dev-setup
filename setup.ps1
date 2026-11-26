# Dev machine setup for Java development on Windows.
# Run in PowerShell as Administrator:
#   irm https://raw.githubusercontent.com/YOUR-USERNAME/dev-setup/main/setup.ps1 | iex
# Safe to run again: anything already installed is skipped.

& {
    # ---------------- Settings: edit these ----------------
    $RepoUrl      = "https://github.com/YOUR-USERNAME/dev-setup.git"
    $RepoDir      = "$HOME\dev-setup"
    $JdkFolder    = "jdk-21*"          # must match the JDK package below
    $MavenVersion = "3.9.9"
    $ToolsDir     = "C:\Tools"         # where Maven is unpacked

    # winget package IDs. Check any ID with: winget search <name>
    $Packages = @(
        "Git.Git",
        "EclipseAdoptium.Temurin.21.JDK",
        "Oracle.MySQL",
        "JetBrains.IntelliJIDEA.Community"   # or JetBrains.IntelliJIDEA.Ultimate
    )
    # ------------------------------------------------------

    $ProgressPreference = "SilentlyContinue"   # makes downloads much faster in PowerShell 5.1
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
        [Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $isAdmin) {
        Write-Host "Please run PowerShell as Administrator and try again." -ForegroundColor Red
        return
    }

    function Update-SessionPath {
        $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                    [Environment]::GetEnvironmentVariable("Path", "User")
    }

    function Add-MachinePath([string]$dir) {
        $current = [Environment]::GetEnvironmentVariable("Path", "Machine")
        if (($current -split ";") -notcontains $dir) {
            [Environment]::SetEnvironmentVariable("Path", "$current;$dir", "Machine")
        }
    }

    function Install-WingetPackage([string]$id) {
        winget list --id $id -e --accept-source-agreements | Out-Null
        if ($LASTEXITCODE -eq 0) {
            Write-Host "[skip] $id is already installed" -ForegroundColor DarkGray
            return
        }
        Write-Host "[install] $id" -ForegroundColor Cyan
        winget install --id $id -e --silent --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -ne 0) {
            Write-Warning "$id may have failed (exit code $LASTEXITCODE)"
        }
    }

    # 1. Install packages (Git included)
    foreach ($p in $Packages) { Install-WingetPackage $p }
    Update-SessionPath

    # 2. JAVA_HOME
    $jdk = Get-ChildItem "C:\Program Files\Eclipse Adoptium" -Directory -Filter $JdkFolder -ErrorAction SilentlyContinue |
           Sort-Object Name -Descending | Select-Object -First 1
    if ($jdk) {
        [Environment]::SetEnvironmentVariable("JAVA_HOME", $jdk.FullName, "Machine")
        Add-MachinePath "$($jdk.FullName)\bin"
        Write-Host "[ok] JAVA_HOME = $($jdk.FullName)" -ForegroundColor Green
    } else {
        Write-Warning "JDK folder not found, JAVA_HOME was not set"
    }

    # 3. Maven (downloaded from Apache, no winget package needed)
    $mavenHome = "$ToolsDir\apache-maven-$MavenVersion"
    if (-not (Test-Path $mavenHome)) {
        Write-Host "[install] Maven $MavenVersion" -ForegroundColor Cyan
        New-Item -ItemType Directory -Force $ToolsDir | Out-Null
        $zip = "$env:TEMP\apache-maven-$MavenVersion.zip"
        Invoke-WebRequest "https://archive.apache.org/dist/maven/maven-3/$MavenVersion/binaries/apache-maven-$MavenVersion-bin.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive $zip -DestinationPath $ToolsDir -Force
        Remove-Item $zip
    } else {
        Write-Host "[skip] Maven $MavenVersion is already installed" -ForegroundColor DarkGray
    }
    [Environment]::SetEnvironmentVariable("MAVEN_HOME", $mavenHome, "Machine")
    Add-MachinePath "$mavenHome\bin"
    Update-SessionPath

    # 4. Get this repo (for the config files) now that Git is installed
    if (Test-Path "$RepoDir\.git") {
        git -C $RepoDir pull
    } else {
        git clone $RepoUrl $RepoDir
    }

    # 5. Copy config files, if present in the repo
    $configs = "$RepoDir\configs"
    if (Test-Path "$configs\settings.xml") {
        New-Item -ItemType Directory -Force "$HOME\.m2" | Out-Null
        Copy-Item "$configs\settings.xml" "$HOME\.m2\settings.xml" -Force
        Write-Host "[ok] Maven settings.xml copied" -ForegroundColor Green
    }
    if (Test-Path "$configs\.gitconfig") {
        Copy-Item "$configs\.gitconfig" "$HOME\.gitconfig" -Force
        Write-Host "[ok] .gitconfig copied" -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "Done. Open a NEW PowerShell window, then check with: java -version; mvn -v; git --version" -ForegroundColor Green
}
