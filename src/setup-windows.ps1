# ============================================================
# setup-windows.ps1 - Windows native dotfiles installer
#
# Usage:
#   .\src\setup-windows.ps1 clone                 # clone repo to %USERPROFILE%\projects\dotfiles
#   .\src\setup-windows.ps1 install               # install dotfiles
#   .\src\setup-windows.ps1 uninstall             # remove dotfiles
#   .\src\setup-windows.ps1 uninstall -All        # remove dotfiles + binaries
#
# Prerequisites: Git.Git must be pre-installed (it provides Git Bash).
#   winget install Git.Git
#
# All other tools (Neovim, Starship, ripgrep, fzf, zig, delta, Python 3.12)
# are installed automatically via winget by the 'install' command when missing.
#
# Dotfiles are read from src/ - the same tree used by Linux/WSL.
# ============================================================

param(
    [Parameter(Position = 0)]
    [ValidateSet('clone', 'install', 'uninstall')]
    [string]$Command = '',
    [switch]$All,
    # install: starship template to use (skips interactive prompt)
    # options: powerline | pills | nerd-font | dracula | seeker | moir | sanmue | sepan
    [string]$StarshipTemplate = ''
)

if (-not $Command) {
    Write-Host "Usage:" -ForegroundColor Cyan
    Write-Host "  .\src\setup-windows.ps1 clone                              # clone repo"
    Write-Host "  .\src\setup-windows.ps1 install                            # install (interactive template selection)"
    Write-Host "  .\src\setup-windows.ps1 install -StarshipTemplate pills     # install with specific template"
    Write-Host "  .\src\setup-windows.ps1 uninstall"
    Write-Host "  .\src\setup-windows.ps1 uninstall -All"
    Write-Host ""
    Write-Host "Templates: powerline | pills | nerd-font | dracula | seeker | moir | sanmue | sepan" -ForegroundColor Gray
    exit 0
}

# ── Clone ──────────────────────────────────────────────────────
if ($Command -eq 'clone') {
    $RepoUrl  = 'https://github.com/AVRC26/dotfiles.git'
    $CloneDir = "$env:USERPROFILE\projects\dotfiles"

    if (Test-Path $CloneDir) {
        Write-Warning "Directory already exists: $CloneDir"
        Write-Warning "Remove it first or pull manually: git -C $CloneDir pull"
        exit 1
    }

    New-Item -ItemType Directory -Force -Path "$env:USERPROFILE\projects" | Out-Null
    Write-Host "Cloning $RepoUrl -> $CloneDir ..." -ForegroundColor Cyan
    git clone --depth 1 $RepoUrl $CloneDir
    Write-Host "`nDone. Next:" -ForegroundColor Green
    Write-Host "  & `"$CloneDir\src\setup-windows.ps1`" install"
    exit 0
}

$ErrorActionPreference = "Stop"
$RepoRoot      = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
$CommonSrc     = Join-Path $RepoRoot "src"
$UserConfigDir = "$env:USERPROFILE\.config"
$NvimConfigDir = "$env:LOCALAPPDATA\nvim"
$NvimDataDir   = "$env:LOCALAPPDATA\nvim-data"

# Available starship templates
$StarshipTemplates = @{
    '1' = 'powerline'
    '2' = 'pills'
    '3' = 'nerd-font'
    '4' = 'dracula'
    '5' = 'seeker'
    '6' = 'moir'
    '7' = 'sanmue'
    '8' = 'sepan'
}

# ── Uninstall ──────────────────────────────────────────────────
if ($Command -eq 'uninstall') {
    Write-Host "=== Uninstalling dotfiles ===" -ForegroundColor Yellow

    # Neovim config + all plugin/cache data
    foreach ($dir in @($NvimConfigDir, $NvimDataDir)) {
        if (Test-Path $dir) {
            Remove-Item $dir -Recurse -Force
            Write-Host "  Removed: $dir" -ForegroundColor Gray
        }
    }

    # Theme, prompt, shell, git config files
    foreach ($f in @(
        "$UserConfigDir\starship.toml",
        "$UserConfigDir\dotfiles-starship-template",
        "$UserConfigDir\dotfiles-theme",
        "$UserConfigDir\gogh-themes.tsv",
        "$UserConfigDir\vscode\theme-template.json",
        "$UserConfigDir\set-theme.ps1",
        "$UserConfigDir\osc-palette.sh",
        "$UserConfigDir\git\theme.conf",
        "$env:USERPROFILE\.dircolors",
        "$env:USERPROFILE\.bashrc",
        "$env:USERPROFILE\.gitconfig",
        "$env:USERPROFILE\.minttyrc"
    )) {
        if (Test-Path $f) {
            Remove-Item $f -Force
            Write-Host "  Removed: $f" -ForegroundColor Gray
        }
    }

    # Remove dirs left behind by the install
    foreach ($dir in @(
        "$UserConfigDir\starship",
        "$UserConfigDir\__pycache__",
        "$UserConfigDir\git",
        "$UserConfigDir\lazygit",
        "$UserConfigDir\yazi",
        "$UserConfigDir\bat",
        "$UserConfigDir\eza",
        "$env:APPDATA\starship",
        "$env:LOCALAPPDATA\lazygit",
        "$env:APPDATA\yazi\config",
        "$env:APPDATA\bat",
        "$env:LOCALAPPDATA\bat",
        "$env:APPDATA\eza"
    )) {
        if (Test-Path $dir) {
            Remove-Item $dir -Recurse -Force
            Write-Host "  Removed: $dir" -ForegroundColor Gray
        }
    }

    # Remove dotfiles lines from PowerShell profile
    $psProfile = $PROFILE
    if (Test-Path $psProfile) {
        $kept = Get-Content $psProfile | Where-Object {
            $_ -notlike '*Invoke-Expression (&starship init powershell)*' -and
            $_ -notlike '*set-theme.ps1*' -and
            $_ -notlike '*_starshipPrompt*'
        }
        if ($kept) {
            Set-Content $psProfile ($kept -join "`n") -Encoding UTF8
        } else {
            Remove-Item $psProfile -Force
        }
        Write-Host "  Cleaned PowerShell profile" -ForegroundColor Gray
    }

    # Remove git theme include
    $ErrorActionPreference = "SilentlyContinue"
    git config --global --unset include.path
    $ErrorActionPreference = "Stop"
    Write-Host "  Cleared git include.path" -ForegroundColor Gray

    if ($All) {
        Write-Host "`nUninstalling binaries ..." -ForegroundColor Yellow
        # Neovim was installed as a zip to user dir — remove it directly
        $nvimBinDir = "$env:USERPROFILE\bin\nvim"
        if (Test-Path $nvimBinDir) {
            Remove-Item $nvimBinDir -Recurse -Force
            Write-Host "  Removed: $nvimBinDir" -ForegroundColor Gray
        }

        foreach ($pkg in @("Starship.Starship", "BurntSushi.ripgrep.MSVC", "junegunn.fzf", "zig.zig", "dandavison.delta", "JesseDuffield.lazygit", "sxyazi.yazi", "sharkdp.bat", "eza-community.eza", "tree-sitter.tree-sitter-cli")) {
            winget uninstall --id $pkg --scope user --silent --force
            if ($LASTEXITCODE -eq 0) {
                Write-Host "  Uninstalled: $pkg" -ForegroundColor Gray
            } else {
                Write-Warning "  Could not uninstall $pkg (exit $LASTEXITCODE) - remove manually via winget uninstall --id $pkg"
            }
        }
    }

    Write-Host "`n=== Uninstall complete ===" -ForegroundColor Cyan
    exit 0
}

# ── Install — prerequisites (auto-install via winget if missing) ───────────────
Write-Host "=== Checking / installing prerequisites ===" -ForegroundColor Cyan

# ── Neovim — zip install to user dir (no admin required) ──────
$NvimBinDir = "$env:USERPROFILE\bin\nvim"
if (Get-Command nvim -ErrorAction SilentlyContinue) {
    Write-Host "  Neovim: already present" -ForegroundColor Gray
} else {
    Write-Host "  Installing Neovim (latest, no admin) ..." -ForegroundColor Cyan
    $nvimRelease = (Invoke-RestMethod "https://api.github.com/repos/neovim/neovim/releases/latest")
    $nvimAsset   = $nvimRelease.assets | Where-Object { $_.name -eq "nvim-win64.zip" } | Select-Object -First 1
    if (-not $nvimAsset) {
        Write-Warning "  Could not find nvim-win64.zip in latest release - install manually from https://github.com/neovim/neovim/releases/latest"
    } else {
        $nvimZip = "$env:TEMP\nvim-win64.zip"
        Invoke-WebRequest -Uri $nvimAsset.browser_download_url -OutFile $nvimZip
        New-Item -ItemType Directory -Force -Path $NvimBinDir | Out-Null
        Expand-Archive -Path $nvimZip -DestinationPath $NvimBinDir -Force
        # The zip extracts into a versioned subfolder e.g. nvim-win64/; find nvim.exe
        $nvimExe = Get-ChildItem -Path $NvimBinDir -Recurse -Filter "nvim.exe" | Select-Object -First 1
        $nvimExeDir = $nvimExe.DirectoryName
        # Add to user PATH if not already there
        $userPath = [System.Environment]::GetEnvironmentVariable('Path', 'User')
        if ($userPath -notlike "*$nvimExeDir*") {
            [System.Environment]::SetEnvironmentVariable('Path', "$userPath;$nvimExeDir", 'User')
            $env:Path += ";$nvimExeDir"
        }
        Remove-Item $nvimZip -Force
        Write-Host "  Neovim installed -> $nvimExeDir" -ForegroundColor Green
        $_anyInstalled = $true
    }
}

# ── Other tools — winget with user scope, fallback to machine ──
$_tools = @(
    @{ Cmd = "starship"; Id = "Starship.Starship";        Label = "Starship" },
    @{ Cmd = "rg";       Id = "BurntSushi.ripgrep.MSVC"; Label = "ripgrep"  },
    @{ Cmd = "fzf";      Id = "junegunn.fzf";            Label = "fzf"      },
    @{ Cmd = "zig";      Id = "zig.zig";                  Label = "zig"      },
    @{ Cmd = "delta";    Id = "dandavison.delta";         Label = "delta"    },
    @{ Cmd = "lazygit";  Id = "JesseDuffield.lazygit";    Label = "lazygit"  },
    @{ Cmd = "yazi";     Id = "sxyazi.yazi";              Label = "yazi"     },
    @{ Cmd = "bat";         Id = "sharkdp.bat";                  Label = "bat"         },
    @{ Cmd = "eza";         Id = "eza-community.eza";            Label = "eza"         },
    @{ Cmd = "tree-sitter"; Id = "tree-sitter.tree-sitter-cli";  Label = "tree-sitter" }
)

$_anyInstalled = $false
foreach ($t in $_tools) {
    if (Get-Command $t.Cmd -ErrorAction SilentlyContinue) {
        Write-Host "  $($t.Label): already present" -ForegroundColor Gray
    } else {
        Write-Host "  Installing $($t.Label) ($($t.Id)) ..." -ForegroundColor Cyan
        winget install --id $t.Id --scope user --silent --accept-package-agreements --accept-source-agreements
        if ($LASTEXITCODE -eq 0) {
            $_anyInstalled = $true
        } else {
            Write-Host "  --scope user not supported for $($t.Label), retrying without scope ..." -ForegroundColor Gray
            winget install --id $t.Id --silent --accept-package-agreements --accept-source-agreements
            if ($LASTEXITCODE -eq 0) {
                $_anyInstalled = $true
            } else {
                Write-Warning "  $($t.Label) install failed (exit $LASTEXITCODE) - install manually: winget install $($t.Id)"
            }
        }
    }
}

if ($_anyInstalled) {
    Write-Host '  Refreshing PATH after winget installs ...' -ForegroundColor Gray
    $machinePath = [System.Environment]::GetEnvironmentVariable('Path', 'Machine')
    $userPath    = [System.Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path    = $machinePath + ';' + $userPath
}

# ── Fonts — FiraCode Nerd Font + Nerd Fonts Symbols Only (user install, no admin) ──
$UserFontsDir = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
New-Item -ItemType Directory -Force -Path $UserFontsDir | Out-Null

function Install-NerdFontFromGitHub {
    param([string]$RepoAssetName, [string]$Label, [string]$FontPattern)

    if (Get-ChildItem -Path $UserFontsDir -Filter $FontPattern -ErrorAction SilentlyContinue) {
        Write-Host "  $($Label) fonts: already installed" -ForegroundColor Gray
        return
    }

    Write-Host "  Installing $Label fonts ..." -ForegroundColor Cyan
    $release  = Invoke-RestMethod "https://api.github.com/repos/ryanoasis/nerd-fonts/releases/latest"
    $asset    = $release.assets | Where-Object { $_.name -eq $RepoAssetName } | Select-Object -First 1
    if (-not $asset) {
        Write-Warning "  Could not find $RepoAssetName in nerd-fonts latest release"
        return
    }

    $zipPath = "$env:TEMP\$RepoAssetName"
    Invoke-WebRequest -Uri $asset.browser_download_url -OutFile $zipPath
    $extractDir = "$env:TEMP\$($RepoAssetName -replace '\.zip$', '')"
    Expand-Archive -Path $zipPath -DestinationPath $extractDir -Force

    $installed = 0
    $shellApp  = New-Object -ComObject Shell.Application
    $fontShell = $shellApp.Namespace(0x14)  # 0x14 = CSIDL_FONTS (user fonts folder)
    Get-ChildItem -Path $extractDir -Filter "*.ttf" -Recurse | ForEach-Object {
        # CopyHere with flag 0x10 (overwrite silently) installs via Shell API —
        # this is the only reliable way to register user fonts without admin.
        $fontShell.CopyHere($_.FullName, 0x10)
        $installed++
    }

    Remove-Item $zipPath -Force
    Remove-Item $extractDir -Recurse -Force
    Write-Host "  $($Label): $installed font files installed -> $UserFontsDir" -ForegroundColor Green
}

Install-NerdFontFromGitHub -RepoAssetName "FiraCode.zip"         -Label "FiraCode Nerd Font"        -FontPattern "FiraCode*"
Install-NerdFontFromGitHub -RepoAssetName "NerdFontsSymbolsOnly.zip" -Label "Nerd Fonts Symbols Only" -FontPattern "SymbolsNerdFont*"

if (-not (Get-Command python -ErrorAction SilentlyContinue)) {
    Write-Warning "  python not found - theme rendering will be skipped. Install manually: winget install Python.Python.3.12"
}

Write-Host "=== Windows dotfiles setup ===" -ForegroundColor Cyan
Write-Host "Source: $CommonSrc" -ForegroundColor Gray

# ── Starship template selection ────────────────────────────────
$ValidTemplates = @('powerline', 'pills', 'nerd-font', 'dracula', 'seeker', 'moir', 'sanmue', 'sepan')
if ($StarshipTemplate -and ($StarshipTemplate -in $ValidTemplates)) {
    $SelectedTemplate = $StarshipTemplate
} else {
    $SelectedTemplate = 'pills'
}
Write-Host "`nStarship template: $SelectedTemplate" -ForegroundColor Green

# ── Neovim config ─────────────────────────────────────────────
Write-Host "`nSetting up Neovim config at $NvimConfigDir ..."
New-Item -ItemType Directory -Force -Path "$NvimConfigDir\colors" | Out-Null
Copy-Item "$CommonSrc\.config\nvim\init.lua" "$NvimConfigDir\init.lua" -Force
Copy-Item "$CommonSrc\.config\nvim\colors\ansi.lua" "$NvimConfigDir\colors\ansi.lua" -Force
Write-Host "  init.lua + colors\ansi.lua" -ForegroundColor Green

# ── Theme templates + renderer ────────────────────────────────
Write-Host "Copying theme templates to $UserConfigDir ..."
New-Item -ItemType Directory -Force -Path $UserConfigDir | Out-Null

# Copy starship templates directory
$StarshipDir = "$UserConfigDir\starship"
New-Item -ItemType Directory -Force -Path $StarshipDir | Out-Null
foreach ($tmpl in @('powerline', 'pills', 'nerd-font', 'dracula', 'seeker', 'moir', 'sanmue', 'sepan')) {
    Copy-Item "$CommonSrc\.config\starship\$tmpl.toml" "$StarshipDir\$tmpl.toml" -Force
}
Write-Host "  Starship templates -> $StarshipDir" -ForegroundColor Green

# Write active template name
Set-Content "$UserConfigDir\dotfiles-starship-template" $SelectedTemplate -Encoding UTF8 -NoNewline
Add-Content "$UserConfigDir\dotfiles-starship-template" ""   # add trailing newline
Write-Host "  Active template: $SelectedTemplate" -ForegroundColor Green

# Copy static 16-color ANSI configs
Copy-Item "$CommonSrc\.config\dircolors" "$env:USERPROFILE\.dircolors" -Force
$gitConfigDir = "$UserConfigDir\git"
New-Item -ItemType Directory -Force -Path $gitConfigDir | Out-Null
Copy-Item "$CommonSrc\.config\git\theme.conf" "$gitConfigDir\theme.conf" -Force

# Lazygit, Yazi, bat, eza static ANSI configs
$LazygitOutDir = "$env:LOCALAPPDATA\lazygit"
New-Item -ItemType Directory -Force -Path $LazygitOutDir | Out-Null
Copy-Item "$CommonSrc\.config\lazygit\config.yml" "$LazygitOutDir\config.yml" -Force

$YaziOutDir = "$env:APPDATA\yazi\config"
New-Item -ItemType Directory -Force -Path $YaziOutDir | Out-Null
foreach ($yf in @("yazi.toml", "keymap.toml", "init.lua", "theme.toml")) {
    Copy-Item "$CommonSrc\.config\yazi\$yf" "$YaziOutDir\$yf" -Force
}
$YaziVertDir = "$YaziOutDir\plugins\vertical-layout.yazi"
New-Item -ItemType Directory -Force -Path $YaziVertDir | Out-Null
Copy-Item "$CommonSrc\.config\yazi\plugins\vertical-layout.yazi\main.lua" "$YaziVertDir\main.lua" -Force

$BatOutDir = "$env:APPDATA\bat"
New-Item -ItemType Directory -Force -Path "$BatOutDir\themes" | Out-Null
Copy-Item "$CommonSrc\.config\bat\config" "$BatOutDir\config" -Force
Get-ChildItem "$BatOutDir\themes\dotfiles-*.tmTheme" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue
Copy-Item "$CommonSrc\.config\bat\themes\bat-ansi.tmTheme" "$BatOutDir\themes\bat-ansi.tmTheme" -Force
New-Item -ItemType Directory -Force -Path "$UserConfigDir\vscode" | Out-Null
Copy-Item "$CommonSrc\.config\vscode\theme-template.json" "$UserConfigDir\vscode\theme-template.json" -Force
if (Get-Command bat -ErrorAction SilentlyContinue) {
    & bat cache --build 2>$null | Out-Null
}

$EzaOutDir = "$env:APPDATA\eza"
New-Item -ItemType Directory -Force -Path $EzaOutDir | Out-Null
Copy-Item "$CommonSrc\.config\eza\theme.yml" "$EzaOutDir\theme.yml" -Force

# Clean up obsolete legacy template/palette files on upgrade
foreach ($stale in @(
    "$UserConfigDir\dircolors-template",
    "$UserConfigDir\gitcolors-template",
    "$UserConfigDir\roles.json",
    "$UserConfigDir\palettes.json",
    "$UserConfigDir\render-theme.py",
    "$NvimConfigDir\theme.lua",
    "$YaziOutDir\bat-theme.lua"
)) {
    if (Test-Path $stale) { Remove-Item $stale -Force -ErrorAction SilentlyContinue }
}
Write-Host "  Static ANSI configs copied (dircolors, git, lazygit, yazi, bat, eza)" -ForegroundColor Green

# Yazi plugins via ya pkg add
if (Get-Command ya -ErrorAction SilentlyContinue) {
    Write-Host "Installing Yazi plugins via ya pkg add ..."
    $yaziPlugins = @(
        @{ Spec = "CColombus/bat";                         Name = "bat" },
        @{ Spec = "yazi-rs/plugins:jump-to-char";          Name = "jump-to-char" },
        @{ Spec = "MasouShizuka/close-and-restore-tab";    Name = "close-and-restore-tab" },
        @{ Spec = "yazi-rs/plugins:chmod";                 Name = "chmod" },
        @{ Spec = "yazi-rs/plugins:diff";                  Name = "diff" },
        @{ Spec = "Lil-Dank/lazygit";                      Name = "lazygit" },
        @{ Spec = "XYenon/clipboard";                      Name = "clipboard" },
        @{ Spec = "yazi-rs/plugins:full-border";           Name = "full-border" },
        @{ Spec = "drekunia/detailed";                     Name = "detailed" },
        @{ Spec = "yazi-rs/plugins:git";                   Name = "git" },
        @{ Spec = "yazi-rs/plugins:toggle-pane";           Name = "toggle-pane" },
        @{ Spec = "yazi-rs/plugins:smart-enter";           Name = "smart-enter" },
        @{ Spec = "Rolv-Apneseth/starship";                Name = "starship" },
        @{ Spec = "ThomasVanRiel/repo-status";             Name = "repo-status" },
        @{ Spec = "WhoSowSee/whatchanged";                 Name = "whatchanged" }
    )
    foreach ($p in $yaziPlugins) {
        if (-not (Test-Path "$YaziOutDir\plugins\$($p.Name).yazi")) {
            & ya pkg add $p.Spec 2>$null | Out-Null
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "  ya pkg add $($p.Spec) failed (continuing)"
            }
        }
    }
    Write-Host "  Yazi plugins ready" -ForegroundColor Green
} else {
    Write-Warning "  ya not found - skipping Yazi plugin install"
}

# ── Write Set-Theme PowerShell helper (pure PowerShell, zero Python) ──
$setThemeScript = @'
# dotfiles Set-Theme helper (Gogh 16-color ANSI via OSC 4/10/11/12) - generated by setup-windows.ps1.
$script:GoghUrl = 'https://raw.githubusercontent.com/Gogh-Co/Gogh/master/data/themes.json'

function Update-GoghCatalog {
    param([string]$TsvPath = "$env:USERPROFILE\.config\gogh-themes.tsv")
    $data = Invoke-RestMethod -Uri $script:GoghUrl -ErrorAction Stop
    $lines = foreach ($t in $data) {
        if (-not $t.name -or -not $t.background -or -not $t.foreground -or -not $t.color_01) { continue }
        $v   = if ($t.variant) { $t.variant } else { 'dark' }
        $cur = if ($t.cursor)  { $t.cursor }  else { $t.foreground }
        $cols = @($t.name, $v, $t.background, $t.foreground, $cur)
        for ($i = 1; $i -le 16; $i++) { $cols += $t.("color_{0:D2}" -f $i) }
        $cols -join '|'
    }
    Set-Content -Path $TsvPath -Value $lines -Encoding UTF8
    Write-Host "INFO: Updated Gogh catalog ($($lines.Count) themes) -> $TsvPath" -ForegroundColor Green
}

function Set-Theme {
    param(
        [Parameter(Position=0)][string]$Theme            = '',
        [Parameter(Position=1)][string]$StarshipTemplate = '',
        [string]$Search                                  = '',
        [string]$Variant                                 = '',
        [switch]$List,
        [switch]$Random,
        [switch]$Update,
        [Alias('vs')][switch]$VSCode
    )
    $cfg      = "$env:USERPROFILE\.config"
    $tsv      = "$cfg\gogh-themes.tsv"
    $tmplFile = "$cfg\dotfiles-starship-template"

    if (-not $Theme -and -not $StarshipTemplate -and -not $Search -and -not $List -and -not $Random -and -not $Update -and -not $VSCode) {
        Write-Host 'Usage: Set-Theme [-Theme NAME] [-StarshipTemplate NAME] [-VSCode|-vs] [-List] [-Search QUERY] [-Random] [-Variant dark|light] [-Update]'
        return
    }

    if ($Update) {
        Update-GoghCatalog -TsvPath $tsv
        if (-not $Theme -and -not $StarshipTemplate -and -not $Search -and -not $List -and -not $Random) { return }
    }

    if ($StarshipTemplate) {
        $tmplPath = "$cfg\starship\$StarshipTemplate.toml"
        if (-not (Test-Path $tmplPath)) {
            Write-Error "Set-Theme: unknown starship template '$StarshipTemplate'"
            return
        }
        $sep = [char]0xE0B0
        (Get-Content $tmplPath -Raw -Encoding UTF8).Replace('{{SEP_TRANS}}', "$sep") |
            Set-Content "$cfg\starship.toml" -Encoding UTF8 -NoNewline
        Set-Content $tmplFile $StarshipTemplate -Encoding UTF8
        Write-Host "INFO: Starship template: $StarshipTemplate" -ForegroundColor Green
        if (-not $Theme -and -not $Search -and -not $List -and -not $Random) { return }
    }

    if ($VSCode -and -not $Theme -and -not $Search -and -not $List -and -not $Random) {
        $activeFile = "$cfg\dotfiles-theme"
        if (-not (Test-Path $activeFile)) {
            Write-Error "Set-Theme: no active theme - pass -Theme NAME with -VSCode"
            return
        }
        $Theme = ((Get-Content $activeFile -Raw).Trim() -split '\|')[0]
    }

    if (-not (Test-Path $tsv)) { Update-GoghCatalog -TsvPath $tsv }
    $rows = Get-Content $tsv -Encoding UTF8

    if ($List -or $Search) {
        $q = $Search.ToLowerInvariant()
        foreach ($r in $rows) {
            $c = $r -split '\|'
            if ($Variant -and $c[1] -ne $Variant) { continue }
            if ($q -and -not $c[0].ToLowerInvariant().Contains($q)) { continue }
            Write-Host ("{0,-34} {1}" -f $c[0], $c[1])
        }
        return
    }

    $match = $null
    if ($Random) {
        $pool = if ($Variant) { $rows | Where-Object { ($_ -split '\|')[1] -eq $Variant } } else { $rows }
        $match = $pool | Get-Random
    } else {
        $normQ = ($Theme.ToLowerInvariant() -replace '[^a-z0-9]', '')
        foreach ($r in $rows) {
            $n = ((($r -split '\|')[0]).ToLowerInvariant() -replace '[^a-z0-9]', '')
            if ($n -eq $normQ) { $match = $r; break }
        }
    }

    if (-not $match) {
        Write-Error "Set-Theme: theme '$Theme' not found - try: Set-Theme -Search '$Theme'"
        return
    }

    $cols = $match -split '\|'
    $name = $cols[0]; $tVar = $cols[1]; $bg = $cols[2]; $fg = $cols[3]; $cur = $cols[4]
    $esc  = [char]0x1B; $bel = [char]0x07

    # Push live OSC 4/10/11/12 to Windows Terminal / OSC-capable console
    $oscOut = "$esc]10;$fg$bel$esc]11;$bg$bel$esc]12;$cur$bel"
    for ($i = 0; $i -lt 16; $i++) {
        $oscOut += "$esc]4;$i;$($cols[$i + 5])$bel"
    }
    [Console]::Write($oscOut)
    $env:DOTFILES_THEME_VARIANT = $tVar

    # Persist for Git Bash & future PowerShell sessions
    $shLines = @(
        "# Generated by Set-Theme (Gogh: $name [$tVar]) - do not edit directly.",
        "export DOTFILES_THEME_VARIANT=`"$tVar`"",
        '[ -t 1 ] || return 0 2>/dev/null || exit 0',
        '[ "${TERM:-dumb}" = "dumb" ] && { return 0 2>/dev/null || exit 0; }',
        '_dot_osc() { printf ''\033]%s\007'' "$1"; }',
        "_dot_osc `"10;$fg`"",
        "_dot_osc `"11;$bg`"",
        "_dot_osc `"12;$cur`""
    )
    for ($i = 0; $i -lt 16; $i++) { $shLines += "_dot_osc `"4;$i;$($cols[$i + 5])`"" }
    $shLines += 'unset -f _dot_osc'
    Set-Content "$cfg\osc-palette.sh" ($shLines -join "`n") -Encoding UTF8
    Set-Content "$cfg\dotfiles-theme" "$name|$tVar" -Encoding UTF8

    Write-Host "INFO: Applied: $name ($tVar)" -ForegroundColor Green

    if ($VSCode) {
        $vsTmpl = "$cfg\vscode\theme-template.json"
        $vsSettings = "$env:APPDATA\Code\User\settings.json"
        if (-not (Test-Path $vsTmpl)) {
            Write-Error "Set-Theme: VS Code template not found ($vsTmpl)"
            return
        }
        $baseTheme = if ($tVar -eq 'light') { 'Default Light Modern' } else { 'Default Dark Modern' }
        $border    = if ($tVar -eq 'light') { $cols[12] } else { $cols[13] }
        $selBg     = if ($tVar -eq 'light') { $cols[12] } else { $cols[13] }
        $hoverBg   = if ($tVar -eq 'light') { $cols[20] } else { $cols[13] }
        $raw = (Get-Content $vsTmpl -Raw -Encoding UTF8) `
            -replace '\{\{BASE_THEME\}\}', $baseTheme `
            -replace '\{\{BG\}\}', $bg -replace '\{\{FG\}\}', $fg -replace '\{\{CURSOR\}\}', $cur `
            -replace '\{\{BORDER\}\}', $border -replace '\{\{SEL_BG\}\}', $selBg -replace '\{\{HOVER_BG\}\}', $hoverBg
        for ($i = 0; $i -lt 16; $i++) { $raw = $raw -replace "\{\{C$i\}\}", $cols[$i + 5] }
        $patch = $raw | ConvertFrom-Json
        $curObj = if ((Test-Path $vsSettings) -and ((Get-Content $vsSettings -Raw).Trim())) {
            Get-Content $vsSettings -Raw -Encoding UTF8 | ConvertFrom-Json
        } else {
            New-Item -ItemType Directory -Force -Path (Split-Path $vsSettings) | Out-Null
            [PSCustomObject]@{}
        }
        foreach ($prop in $patch.PSObject.Properties) {
            $curObj | Add-Member -NotePropertyName $prop.Name -NotePropertyValue $prop.Value -Force
        }
        $curObj | ConvertTo-Json -Depth 10 | Set-Content $vsSettings -Encoding UTF8
        Write-Host "INFO: Updated VS Code theme: $name ($tVar) -> $vsSettings" -ForegroundColor Cyan
    }
}

function Get-Theme {
    $themeFile = "$env:USERPROFILE\.config\dotfiles-theme"
    $tmplFile  = "$env:USERPROFILE\.config\dotfiles-starship-template"

    if (-not (Test-Path $themeFile)) {
        Write-Error "Get-Theme: no active theme - run Set-Theme first"
        return
    }

    $parts    = ((Get-Content $themeFile -Raw).Trim()) -split '\|'
    $template = if (Test-Path $tmplFile) { (Get-Content $tmplFile -Raw).Trim() } else { 'unknown' }

    Write-Host "Theme:    $($parts[0])" -ForegroundColor Cyan
    Write-Host "Variant:  $($parts[1])" -ForegroundColor Cyan
    Write-Host "Template: $template"     -ForegroundColor Cyan
}

# Re-apply active Gogh OSC palette on PowerShell startup
if (Test-Path "$env:USERPROFILE\.config\dotfiles-theme") {
    $active = ((Get-Content "$env:USERPROFILE\.config\dotfiles-theme" -Raw).Trim()) -split '\|'
    if ($active[0]) { Set-Theme -Theme $active[0] | Out-Null }
}

if (Get-Command fzf -ErrorAction SilentlyContinue) {
    $env:FZF_DEFAULT_OPTS = if ($env:FZF_DEFAULT_OPTS) { "$env:FZF_DEFAULT_OPTS --color=16" } else { '--color=16' }
}

if (Get-Command lazygit -ErrorAction SilentlyContinue) {
    Set-Alias -Name lg -Value lazygit -Scope Global -ErrorAction SilentlyContinue
}

if (Get-Command eza -ErrorAction SilentlyContinue) {
    $env:EZA_CONFIG_DIR = "$env:APPDATA\eza"
    function ll { eza -la --icons=auto --git --git-repos --group-directories-first @args }
    function la { eza -a --icons=auto --git --group-directories-first @args }
    function lt { eza --tree --level=2 --icons=auto --git --group-directories-first @args }
}

if (Get-Command yazi -ErrorAction SilentlyContinue) {
    function ly {
        $tmp = [System.IO.Path]::GetTempFileName()
        yazi $args --cwd-file="$tmp"
        $cwd = Get-Content -Path $tmp -Encoding UTF8 -Raw -ErrorAction SilentlyContinue
        if ($cwd) {
            $cwd = $cwd.Trim()
            # Unwrap Yazi virtual search URLs (e.g. search://whatchanged 1//C:\path -> C:\path)
            if ($cwd -match '^search://[^/]+/(/.+|[A-Za-z]:.+)$') {
                $cwd = $Matches[1]
            }
        }
        if ($cwd -and $cwd -ne $PWD.Path -and (Test-Path -LiteralPath $cwd -PathType Container)) {
            Set-Location -LiteralPath $cwd
        }
        Remove-Item -Path $tmp -Force -ErrorAction SilentlyContinue
    }
}
'@
Set-Content "$UserConfigDir\set-theme.ps1" $setThemeScript -Encoding UTF8
Write-Host "  set-theme.ps1 written" -ForegroundColor Green

# ── Apply default Gogh theme (Catppuccin Macchiato) ───────────
Write-Host "Applying default Gogh theme (Catppuccin Macchiato) ..."
. "$UserConfigDir\set-theme.ps1"
try {
    Set-Theme -Update -StarshipTemplate $SelectedTemplate -Theme 'Catppuccin Macchiato'
    git config --global include.path "$gitConfigDir\theme.conf"
    Write-Host "  Default theme applied (Catppuccin Macchiato, template: $SelectedTemplate)" -ForegroundColor Green
} catch {
    Write-Warning "Initial Gogh theme setup failed (offline?) - run: Set-Theme -Update -Theme 'Catppuccin Macchiato'"
}

# ── Shell configs ─────────────────────────────────────────────
Write-Host "Copying .bashrc and .gitconfig ..."
Copy-Item "$CommonSrc\.bashrc"    "$env:USERPROFILE\.bashrc"    -Force
Copy-Item "$CommonSrc\.gitconfig" "$env:USERPROFILE\.gitconfig" -Force
Write-Host "  .bashrc, .gitconfig" -ForegroundColor Green

# ── minttyrc (mintty terminal config) ─────────────────────────
if (Test-Path "$CommonSrc\.minttyrc") {
    Copy-Item "$CommonSrc\.minttyrc" "$env:USERPROFILE\.minttyrc" -Force
    Write-Host "  .minttyrc" -ForegroundColor Green
}

# ── Neovim plugins ────────────────────────────────────────────
Write-Host "Installing Neovim plugins via lazy.nvim ..."
& nvim --headless "+Lazy! sync" +qa
Write-Host "  Plugins installed" -ForegroundColor Green

Write-Host "Compiling tree-sitter parsers (this may take a few minutes) ..."
& nvim --headless +qa
Write-Host "  Tree-sitter parsers compiled" -ForegroundColor Green

# ── PowerShell profile (starship + Set-Theme) ─────────────────
$psProfile = $PROFILE
Write-Host "Configuring PowerShell profile at $psProfile ..."
if (-not (Test-Path $psProfile)) {
    New-Item -ItemType File -Force -Path $psProfile | Out-Null
}
$starshipLine   = 'Invoke-Expression (&starship init powershell)'
$setThemeLine   = '. "$env:USERPROFILE\.config\set-theme.ps1"'
$profileContent = Get-Content $psProfile -ErrorAction SilentlyContinue

if (-not ($profileContent | Select-String -SimpleMatch $starshipLine)) {
    Add-Content $psProfile "`n$starshipLine"
    Write-Host "  Starship init added to PowerShell profile" -ForegroundColor Green
} else {
    Write-Host "  Starship already in PowerShell profile" -ForegroundColor Yellow
}
if (-not ($profileContent | Select-String -SimpleMatch 'set-theme.ps1')) {
    Add-Content $psProfile "`n$setThemeLine"
    Write-Host "  Set-Theme added to PowerShell profile" -ForegroundColor Green
} else {
    Write-Host "  Set-Theme already in PowerShell profile" -ForegroundColor Yellow
}

# BCE fix — must come after Starship init so $function:prompt is already Starship's.
# Windows Terminal: emit \e[?117h (DECECM off) before each render — disables BCE so new
# scroll lines use the default background, not the prompt's last segment color.
# Append \e[?117l at the END of the prompt string to re-enable BCE immediately after the
# prompt is drawn — this allows apps (nvim, less, etc.) that rely on BCE for background
# fills to work correctly when launched from the prompt.
# VS Code (xterm.js): mode 117 unsupported; instead inject \e[49m\e[2K after each \n in
# the prompt string — resets bg then erases the freshly-scrolled line before line 2 draws.
# See: https://github.com/microsoft/terminal/discussions/19747
$bceFix = @'

$script:_starshipPrompt = $function:prompt
if ($env:WT_SESSION) {
    function prompt {
        $esc = [char]27
        [Console]::Write("${esc}[?117h")
        return (& $script:_starshipPrompt) + "${esc}[?117l"
    }
} elseif ($env:TERM_PROGRAM -eq 'vscode') {
    function prompt {
        $esc = [char]27
        return (& $script:_starshipPrompt) -replace "`r?`n", "${esc}[K`n${esc}[49m${esc}[2K"
    }
}
'@
if (-not ($profileContent | Select-String -SimpleMatch '_starshipPrompt')) {
    Add-Content $psProfile $bceFix
    Write-Host "  BCE fix (WT background streak) added to PowerShell profile" -ForegroundColor Green
} else {
    Write-Host "  BCE fix already in PowerShell profile" -ForegroundColor Yellow
}

Write-Host "`n=== Setup complete! ===" -ForegroundColor Cyan
Write-Host ""
Write-Host "Next steps:" -ForegroundColor White
Write-Host "  1. Restart your terminal"
Write-Host "  2. Open nvim - plugins install on first launch (zig compiles tree-sitter parsers)"
Write-Host '  3. Switch themes:    Set-Theme catppuccin macchiato'
Write-Host '  4. Change template:  Set-Theme catppuccin macchiato powerline'
Write-Host '  5. List themes:      Set-Theme --help'
