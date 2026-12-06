# cw for Windows PowerShell - terminal UI for browsing Claude Code tools (ccview)
# Uninstall:
#   irm https://raw.githubusercontent.com/ayii0111/cw-win/main/uninstall.ps1 | iex
# or download, review, then run:
#   irm https://raw.githubusercontent.com/ayii0111/cw-win/main/uninstall.ps1 -OutFile uninstall.ps1
#   .\uninstall.ps1
# (kept ASCII-only so Windows PowerShell 5.1 reads it correctly with or without a BOM)

# ---------------------------------------------------------------------------
# Runs inside a script block so `irm | iex` never calls `exit` in the caller's session.
& {
    $Name = 'cw'
    $RepoRaw = 'https://raw.githubusercontent.com/ayii0111/cw-win/main'
    $Scripts = @()
    $Downloads = @(@{ Url = 'https://github.com/ayii0111/cw-win/releases/latest/download/cw.exe'; Dest = 'bin\cw.exe' })
    $ExtraFiles = @()
    $ErrorActionPreference = 'Stop'

    $Root = Join-Path $env:LOCALAPPDATA 'cc-win-tools'
    $Bin = Join-Path $Root 'bin'

    function Write-Step([string]$msg) { Write-Host "  - $msg" -ForegroundColor Green }

    function Get-UserPath {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment')
        try { [string]$key.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames) }
        finally { $key.Close() }
    }

    function Set-UserPath([string]$value) {
        $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        try { $key.SetValue('Path', $value, [Microsoft.Win32.RegistryValueKind]::ExpandString) }
        finally { $key.Close() }
        [Environment]::SetEnvironmentVariable('CC_WIN_TOOLS_REFRESH', '1', 'User')
        [Environment]::SetEnvironmentVariable('CC_WIN_TOOLS_REFRESH', $null, 'User')
    }

    function Remove-FromPathList([string]$pathList, [string]$dir) {
        (($pathList -split ';') | Where-Object { $_ -and $_.TrimEnd('\') -ine $dir }) -join ';'
    }

    function Remove-IfEmpty([string]$dir) {
        if ((Test-Path -LiteralPath $dir) -and -not (Get-ChildItem -LiteralPath $dir -Force)) {
            Remove-Item -LiteralPath $dir -Force
            return $true
        }
        return $false
    }

    Write-Host "Uninstalling $Name ..." -ForegroundColor Cyan

    $targets = @($Scripts | ForEach-Object { Join-Path $Bin $_ }) + @($Downloads | ForEach-Object { Join-Path $Root $_.Dest })
    foreach ($t in $targets) {
        if (-not (Test-Path -LiteralPath $t)) { continue }
        try {
            Remove-Item -LiteralPath $t -Force
        } catch {
            throw "[$Name] cannot remove $t (is $Name still running?): $($_.Exception.Message)"
        }
        Write-Step "removed $t"
        $parent = Split-Path -Parent $t
        if ($parent -ne $Bin) { [void](Remove-IfEmpty $parent) }
    }
    foreach ($f in $ExtraFiles) { Remove-Item -LiteralPath $f -Force -ErrorAction SilentlyContinue }

    # The bin folder is shared by all cc-win-tools; only drop it from PATH once it is empty.
    if (-not (Test-Path -LiteralPath $Bin) -or (Remove-IfEmpty $Bin)) {
        $userPath = Get-UserPath
        $cleaned = Remove-FromPathList $userPath $Bin
        if ($cleaned -ne $userPath.TrimEnd(';')) {
            Set-UserPath $cleaned
            Write-Step "removed $Bin from the user PATH"
        }
        $env:Path = Remove-FromPathList $env:Path $Bin
        [void](Remove-IfEmpty $Root)
    }

    Write-Host "$Name has been uninstalled." -ForegroundColor Cyan
}
