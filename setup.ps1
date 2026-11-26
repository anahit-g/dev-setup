# Dev machine setup for Java development on Windows.
# Installs: Git, latest Java (Temurin JDK), latest Maven, IntelliJ IDEA,
#           MySQL Server (root/root, port 3306), MySQL Workbench.
# Run in PowerShell as Administrator:
#   irm https://raw.githubusercontent.com/anahit-g/dev-setup/main/setup.ps1 | iex
# Safe to run again: anything already installed or configured is skipped.

& {
    # ---------------- Settings: edit these ----------------
    $RepoUrl         = "https://github.com/anahit-g/dev-setup.git"
    $RepoDir         = "$HOME\dev-setup"
    $ToolsDir        = "C:\Tools"          # where Maven is unpacked
    $FallbackJava    = 25                  # used only if the latest-version lookup fails
    $FallbackMaven   = "3.9.11"            # used only if the latest-version lookup fails

    # Local MySQL only. Never use these settings for a real server.
    $MySqlService    = "MySQL"
    $MySqlRootPass   = "root"
    $MySqlPort       = 3306
    $MySqlDataDir    = "C:\ProgramData\MySQL\data"
    $MySqlIni        = "C:\ProgramData\MySQL\my.ini"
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

    # 1. Work out the latest Java version (newest released Temurin JDK)
    try {
        $JavaVersion = [int](Invoke-RestMethod "https://api.adoptium.net/v3/info/available_releases").most_recent_feature_release
    } catch {
        Write-Warning "Could not look up the latest Java version, using $FallbackJava"
        $JavaVersion = $FallbackJava
    }
    Write-Host "Java version to install: $JavaVersion" -ForegroundColor Cyan

    # 2. Install apps (Maven is handled separately below, it has no winget package)
    $Packages = @(
        "Git.Git",
        "EclipseAdoptium.Temurin.$JavaVersion.JDK",
        "JetBrains.IntelliJIDEA",
        "Oracle.MySQL",
        "Oracle.MySQLWorkbench"
    )
    foreach ($p in $Packages) { Install-WingetPackage $p }
    Update-SessionPath

    # 3. JAVA_HOME
    $jdk = Get-ChildItem "C:\Program Files\Eclipse Adoptium" -Directory -ErrorAction SilentlyContinue |
           Where-Object { $_.Name -match "^jdk-$JavaVersion(\D|$)" } |
           Sort-Object Name -Descending | Select-Object -First 1
    if ($jdk) {
        [Environment]::SetEnvironmentVariable("JAVA_HOME", $jdk.FullName, "Machine")
        Add-MachinePath "$($jdk.FullName)\bin"
        Write-Host "[ok] JAVA_HOME = $($jdk.FullName)" -ForegroundColor Green
    } else {
        Write-Warning "JDK $JavaVersion folder not found, JAVA_HOME was not set"
    }

    # 4. Maven: latest stable release (skips alpha/beta/rc versions)
    try {
        $meta = [xml](Invoke-WebRequest "https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven/maven-metadata.xml" -UseBasicParsing).Content
        $MavenVersion = $meta.metadata.versioning.versions.version |
                        Where-Object { $_ -match '^\d+\.\d+\.\d+$' } |
                        Sort-Object { [version]$_ } | Select-Object -Last 1
    } catch {
        Write-Warning "Could not look up the latest Maven version, using $FallbackMaven"
        $MavenVersion = $FallbackMaven
    }
    $mavenHome = "$ToolsDir\apache-maven-$MavenVersion"
    if (-not (Test-Path $mavenHome)) {
        Write-Host "[install] Maven $MavenVersion" -ForegroundColor Cyan
        New-Item -ItemType Directory -Force $ToolsDir | Out-Null
        $zip = "$env:TEMP\apache-maven-$MavenVersion.zip"
        Invoke-WebRequest "https://repo.maven.apache.org/maven2/org/apache/maven/apache-maven/$MavenVersion/apache-maven-$MavenVersion-bin.zip" -OutFile $zip -UseBasicParsing
        Expand-Archive $zip -DestinationPath $ToolsDir -Force
        Remove-Item $zip
    } else {
        Write-Host "[skip] Maven $MavenVersion is already installed" -ForegroundColor DarkGray
    }
    # Remove older Maven versions from PATH, then point to this one
    $machinePath = [Environment]::GetEnvironmentVariable("Path", "Machine")
    $cleaned = ($machinePath -split ";" | Where-Object { $_ -notmatch '\\apache-maven-[^\\]+\\bin$' }) -join ";"
    [Environment]::SetEnvironmentVariable("Path", $cleaned, "Machine")
    [Environment]::SetEnvironmentVariable("MAVEN_HOME", $mavenHome, "Machine")
    Add-MachinePath "$mavenHome\bin"
    Write-Host "[ok] MAVEN_HOME = $mavenHome" -ForegroundColor Green
    Update-SessionPath

    # 5. MySQL Server: create the Windows service and set the root password
    $mysqlBase = Get-ChildItem "C:\Program Files\MySQL" -Directory -Filter "MySQL Server *" -ErrorAction SilentlyContinue |
                 Sort-Object Name -Descending | Select-Object -First 1
    if (-not $mysqlBase) {
        Write-Warning "MySQL Server folder not found, skipping MySQL setup"
    } elseif (Get-Service $MySqlService -ErrorAction SilentlyContinue) {
        Write-Host "[skip] MySQL service '$MySqlService' already exists" -ForegroundColor DarkGray
        Start-Service $MySqlService -ErrorAction SilentlyContinue
    } else {
        Write-Host "[setup] MySQL server ($($mysqlBase.Name))" -ForegroundColor Cyan
        $bin = "$($mysqlBase.FullName)\bin"
        New-Item -ItemType Directory -Force (Split-Path $MySqlIni) | Out-Null
        @(
            "[mysqld]",
            "basedir=$($mysqlBase.FullName -replace '\\','/')",
            "datadir=$($MySqlDataDir -replace '\\','/')",
            "port=$MySqlPort"
        ) | Set-Content $MySqlIni -Encoding Ascii

        $freshData = -not (Test-Path $MySqlDataDir)
        if ($freshData) {
            & "$bin\mysqld.exe" --defaults-file="$MySqlIni" --initialize-insecure --console
        } else {
            Write-Host "Existing MySQL data found in $MySqlDataDir, keeping it" -ForegroundColor DarkGray
        }
        & "$bin\mysqld.exe" --install $MySqlService --defaults-file="$MySqlIni"
        Start-Service $MySqlService

        if ($freshData) {
            & "$bin\mysql.exe" -u root --skip-password --port=$MySqlPort -e "ALTER USER 'root'@'localhost' IDENTIFIED BY '$MySqlRootPass';"
            if ($LASTEXITCODE -eq 0) {
                Write-Host "[ok] MySQL running on port $MySqlPort, user root / password $MySqlRootPass" -ForegroundColor Green
            } else {
                Write-Warning "MySQL is installed but setting the root password failed"
            }
        }
        Add-MachinePath $bin
        Update-SessionPath
    }

    # 6. Get this repo (for the config files) now that Git is installed
    if (Test-Path "$RepoDir\.git") {
        git -C $RepoDir pull
    } else {
        git clone $RepoUrl $RepoDir
    }

    # 7. Copy config files, if present in the repo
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
    Write-Host "Done. Open a NEW PowerShell window, then check with:" -ForegroundColor Green
    Write-Host "  java -version; mvn -v; git --version; mysql -u root -proot -e `"SELECT VERSION();`"" -ForegroundColor Green
}
