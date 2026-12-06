# cw for Windows PowerShell - terminal UI for browsing Claude Code tools (ccview)
# Install:
#   irm https://raw.githubusercontent.com/ayii0111/cw-win/main/install.ps1 | iex
# or download, review, then run:
#   irm https://raw.githubusercontent.com/ayii0111/cw-win/main/install.ps1 -OutFile install.ps1
#   .\install.ps1
# (kept ASCII-only so Windows PowerShell 5.1 reads it correctly with or without a BOM)

# ---------------------------------------------------------------------------
# Everything runs inside a script block: `irm | iex` runs this text in the
# caller's session, so the script must never call `exit` (it would close the
# window) and must not leave helper functions behind.
& {
    $Name = 'cw'
    $RepoRaw = 'https://raw.githubusercontent.com/ayii0111/cw-win/main'
    $Scripts = @()
    $Downloads = @(@{ Url = 'https://github.com/ayii0111/cw-win/releases/latest/download/cw.exe'; Dest = 'bin\cw.exe' })
    $NeedNode = $false
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'   # the progress bar makes downloads very slow on PowerShell 5.1
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $Root = Join-Path $env:LOCALAPPDATA 'cc-win-tools'
    $Bin = Join-Path $Root 'bin'
    # Set when run as a file (.\install.ps1); empty under `irm | iex`.
    $SourceDir = $PSScriptRoot

    function Write-Step([string]$msg) { Write-Host "  + $msg" -ForegroundColor Green }

    function Save-Url([string]$url, [string]$dest) {
        $tmp = "$dest.download"
        try {
            Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $tmp
        } catch {
            Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue
            throw "[$Name] download failed: $url ($($_.Exception.Message))"
        }
        if ((Get-Item -LiteralPath $tmp).Length -eq 0) { throw "[$Name] downloaded file is empty: $url" }
        Move-Item -LiteralPath $tmp -Destination $dest -Force
        try { Unblock-File -LiteralPath $dest } catch { }
    }

    # A file of this repo: copied from the checkout next to install.ps1, else downloaded.
    function Save-RepoFile([string]$file, [string]$dest) {
        $local = if ($SourceDir) { Join-Path $SourceDir $file }
        if ($local -and (Test-Path -LiteralPath $local -PathType Leaf)) {
            Copy-Item -LiteralPath $local -Destination $dest -Force
            try { Unblock-File -LiteralPath $dest } catch { }
        } else {
            Save-Url "$RepoRaw/$file" $dest
        }
    }

    function Get-UserPath {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
        try { [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) }
        finally { $key.Close() }
    }

    # Written straight to the registry to keep entries like %USERPROFILE%\... unexpanded.
    function Set-UserPath([string]$value) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        try { $key.SetValue('Path', $value, [Microsoft.Win32.RegistryValueKind]::ExpandString) }
        finally { $key.Close() }
        # Setting a user variable broadcasts WM_SETTINGCHANGE, so new terminals see the new PATH.
        [Environment]::SetEnvironmentVariable('CC_WIN_TOOLS_REFRESH', '1', 'User')
        [Environment]::SetEnvironmentVariable('CC_WIN_TOOLS_REFRESH', $null, 'User')
    }

    function Test-InPath([string]$pathList, [string]$dir) {
        [bool](($pathList -split ';') | Where-Object { $_ -and $_.TrimEnd('\') -ieq $dir })
    }

    # .ps1 commands only run when the execution policy allows local scripts.
    function Confirm-ExecutionPolicy {
        $list = Get-ExecutionPolicy -List
        $policyOf = { param($scope) [string]($list | Where-Object { $_.Scope -eq $scope }).ExecutionPolicy }
        foreach ($gpo in 'MachinePolicy', 'UserPolicy') {
            $p = & $policyOf $gpo
            if ($p -ne 'Undefined') {
                if ($p -in 'Restricted', 'AllSigned') {
                    Write-Warning "[$Name] execution policy is locked to '$p' by group policy; .ps1 commands may not run."
                }
                return
            }
        }
        $p = & $policyOf 'CurrentUser'
        if ($p -eq 'Undefined') { $p = & $policyOf 'LocalMachine' }
        if ($p -notin 'Undefined', 'Restricted', 'AllSigned') { return }
        # Warns (and may raise an error) when a Process-scope policy such as -ExecutionPolicy Bypass
        # overrides it, but the CurrentUser setting is still saved.
        try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -WarningAction SilentlyContinue } catch { }
        if ((Get-ExecutionPolicy -Scope CurrentUser) -eq 'RemoteSigned') {
            Write-Step 'execution policy (CurrentUser) set to RemoteSigned so .ps1 commands can run'
        } else {
            Write-Warning "[$Name] could not set the execution policy; run: Set-ExecutionPolicy -Scope CurrentUser RemoteSigned"
        }
    }

    Write-Host "Installing $Name ..." -ForegroundColor Cyan

    if ($PSVersionTable.PSVersion.Major -lt 5) { throw "[$Name] PowerShell 5.0 or newer is required" }
    if ($env:OS -ne 'Windows_NT') { throw "[$Name] this installer is for Windows" }
    if ($NeedNode) {
        if (-not (Get-Command node -CommandType Application -ErrorAction SilentlyContinue)) {
            throw "[$Name] node not found. Install Node.js 18+ first: winget install OpenJS.NodeJS.LTS"
        }
        & node -e 'process.exit(parseInt(process.versions.node) >= 18 ? 0 : 1)'
        if ($LASTEXITCODE -ne 0) { throw "[$Name] Node.js $(& node -v) is too old, 18 or newer is required" }
    }
    if (-not (Get-Command claude -CommandType Application -ErrorAction SilentlyContinue)) {
        Write-Warning "[$Name] claude not found in PATH; install Claude Code before using $Name"
    }

    New-Item -ItemType Directory -Force -Path $Bin | Out-Null
    foreach ($file in $Scripts) {
        Save-RepoFile $file (Join-Path $Bin $file)
        Write-Step "$file -> $Bin"
    }
    foreach ($d in $Downloads) {
        $dest = Join-Path $Root $d.Dest
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
        Write-Host "  downloading $($d.Url) ..."
        # Optional: Sha256Url (a "<hash>  <name>" file) to verify, Unzip (the file to take out of a zip).
        $file = if ($d.Unzip) { Join-Path $env:TEMP ("cc-win-tools-" + [guid]::NewGuid() + '.zip') } else { $dest }
        Save-Url $d.Url $file
        try {
            if ($d.Sha256Url) {
                # Release assets come back as bytes (application/octet-stream).
                $content = (Invoke-WebRequest -UseBasicParsing -Uri $d.Sha256Url).Content
                if ($content -is [byte[]]) { $content = [Text.Encoding]::ASCII.GetString($content) }
                $expected = ($content.Trim() -split '\s+')[0]
                $actual = (Get-FileHash -Algorithm SHA256 -LiteralPath $file).Hash
                if ($actual -ne $expected) {
                    Remove-Item -LiteralPath $file -Force
                    throw "[$Name] checksum mismatch for $($d.Url)"
                }
                Write-Step 'checksum verified'
            }
            if ($d.Unzip) {
                $tmpDir = "$file.d"
                Expand-Archive -LiteralPath $file -DestinationPath $tmpDir -Force
                $inner = Get-ChildItem -LiteralPath $tmpDir -Recurse -File -Filter $d.Unzip | Select-Object -First 1
                if (-not $inner) { throw "[$Name] $($d.Unzip) not found in $($d.Url)" }
                Copy-Item -LiteralPath $inner.FullName -Destination $dest -Force
                try { Unblock-File -LiteralPath $dest } catch { }
            }
        } finally {
            if ($d.Unzip) {
                Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
                Remove-Item -LiteralPath "$file.d" -Recurse -Force -ErrorAction SilentlyContinue
            }
        }
        Write-Step "$($d.Dest) -> $Root"
    }

    if (-not (Test-InPath (Get-UserPath) $Bin)) {
        $current = (Get-UserPath).TrimEnd(';')
        Set-UserPath ($(if ($current) { "$current;$Bin" } else { $Bin }))
        Write-Step "added $Bin to the user PATH"
    }
    if (-not (Test-InPath $env:Path $Bin)) { $env:Path = "$($env:Path.TrimEnd(';'));$Bin" }

    Confirm-ExecutionPolicy

    $found = @(Get-Command $Name -All -ErrorAction SilentlyContinue)
    if ($found.Count -and -not ($found[0].Source -and $found[0].Source.StartsWith($Bin, [StringComparison]::OrdinalIgnoreCase))) {
        $where = if ($found[0].Source) { $found[0].Source } else { $found[0].Definition }
        Write-Warning "[$Name] '$Name' currently resolves to $($found[0].CommandType) '$where', which takes precedence over this tool"
    }

    Write-Host "Done! Run '$Name' to start (this window is ready; other open windows need a restart)." -ForegroundColor Cyan
    Write-Host "Uninstall: irm $RepoRaw/uninstall.ps1 | iex"
}
