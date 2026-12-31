# =====================================================================
# 1. 通用环境配置 (适用于交互式和非交互式)
# =====================================================================
$Env:LESSCHARSET = "utf-8"
[console]::InputEncoding = [console]::OutputEncoding = New-Object System.Text.UTF8Encoding

# 加载密钥/环境变量
$apiKeyFile = Join-Path $HOME ".config\secret.env"
if (Test-Path $apiKeyFile) {
    try {
        Get-Content $apiKeyFile | ForEach-Object {
            if ($_ -notmatch '^\s*#' -and $_ -match '=') {
                $name, $value = $_.Split('=', 2)
                Set-Content "env:\$name" $value
            }
        }
    } catch {}
}

$Env:EDITOR="nvim"
$Env:OPENCODE_EXPERIMENTAL_BACKGROUND_SUBAGENTS = "true"
$Env:OPENCODE_CONFIG = Join-Path $HOME ".config\opencode\opencode.windows.json"

$env:CMAKE_C_COMPILER_LAUNCHER = "ccache"
$env:CMAKE_CXX_COMPILER_LAUNCHER = "ccache"

# Pscx 使用 PowerShell 原生模块自动加载：启动时不导入，也不定义同名包装函数。
# 首次执行命令或补全参数时才加载模块，保留原生参数补全。



# cmake 包装器：在执行 cmake 时自动加载 VS 编译环境
function cmake {
    if (-not $env:VCINSTALLDIR) {
        Write-Host "Auto-loading Visual Studio environment variables..." -ForegroundColor Cyan
        Import-VisualStudioVars 2022 -Architecture x64
    }
    $cmd = Get-Command cmake -CommandType Application -ErrorAction SilentlyContinue
    if ($cmd) { & $cmd[0] @args } else { Write-Error "cmake.exe not found on PATH." }
}
function cmake.exe { cmake @args }

# ssh-copy-id 包装函数 (支持自动发现 ~/.ssh/*.pub、-i 指定公钥及透传 ssh 参数)
function ssh-copy-id {
    $identityFile = $null
    $sshArgs = [System.Collections.Generic.List[string]]::new()

    for ($idx = 0; $idx -lt $args.Count; $idx++) {
        $arg = [string]$args[$idx]
        if ($arg -eq '-i' -and ($idx + 1) -lt $args.Count) {
            $identityFile = [string]$args[++$idx]
        } elseif ($arg -in '-h', '--help') {
            Write-Output "Usage: ssh-copy-id [-i identity_file] [ssh_options] [user@]hostname"
            return
        } else {
            $sshArgs.Add($arg)
        }
    }

    if ($sshArgs.Count -eq 0) {
        Write-Error "Usage: ssh-copy-id [-i identity_file] [ssh_options] [user@]hostname"
        return
    }

    $sshDir = Join-Path $HOME '.ssh'
    if ($identityFile) {
        $candidates = [System.Collections.Generic.List[string]]::new()
        $isRooted = [System.IO.Path]::IsPathRooted($identityFile)
        if ($identityFile.EndsWith('.pub', [StringComparison]::OrdinalIgnoreCase)) {
            $candidates.Add($identityFile)
            if (-not $isRooted) { $candidates.Add((Join-Path $sshDir $identityFile)) }
        } else {
            $candidates.Add("$identityFile.pub")
            if (-not $isRooted) { $candidates.Add((Join-Path $sshDir "$identityFile.pub")) }
            $candidates.Add($identityFile)
            if (-not $isRooted) { $candidates.Add((Join-Path $sshDir $identityFile)) }
        }
        $identityFile = $candidates | Where-Object { Test-Path $_ -PathType Leaf } | Select-Object -First 1
    } else {
        $priority = @('id_ed25519.pub', 'id_rsa.pub', 'id_ecdsa.pub', 'id_dsa.pub')
        $pubFiles = @(
            Get-ChildItem -Path $sshDir -Filter '*.pub' -File -ErrorAction SilentlyContinue |
                Sort-Object @{ Expression = { $i = [array]::IndexOf($priority, $_.Name); if ($i -ge 0) { $i } else { $priority.Count } } }, Name
        )
        if ($pubFiles.Count -eq 1) {
            $identityFile = $pubFiles[0].FullName
        } elseif ($pubFiles.Count -gt 1) {
            Write-Host "检测到多个公钥文件，请选择要使用的公钥：" -ForegroundColor Cyan
            for ($i = 0; $i -lt $pubFiles.Count; $i++) {
                Write-Host "  [$($i + 1)] $($pubFiles[$i].Name)"
            }
            $choice = Read-Host "输入编号 (1-$($pubFiles.Count)，默认 1)"
            if ([string]::IsNullOrWhiteSpace($choice)) { $choice = '1' }
            $parsed = 0
            if (-not [int]::TryParse($choice, [ref]$parsed) -or $parsed -lt 1 -or $parsed -gt $pubFiles.Count) {
                Write-Error "无效选择: $choice"
                return
            }
            $identityFile = $pubFiles[$parsed - 1].FullName
        }
    }

    if (-not $identityFile -or -not (Test-Path $identityFile -PathType Leaf)) {
        Write-Error "未找到公钥文件，请先使用 ssh-keygen 生成，或用 -i 指定公钥路径。"
        return
    }

    $pubKey = (Get-Content -Raw -Path $identityFile).Trim()
    if (-not $pubKey) {
        Write-Error "公钥文件为空: $identityFile"
        return
    }
    if ($pubKey -match 'PRIVATE KEY') {
        Write-Error "拒绝上传私钥文件: $identityFile，请指定对应的 .pub 公钥文件。"
        return
    }

    $remoteCmd = "mkdir -p ~/.ssh && chmod 700 ~/.ssh && tr -d '\r' >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys"
    $pubKey | & ssh @sshArgs $remoteCmd
    if ($LASTEXITCODE -eq 0) {
        Write-Host "已成功将公钥 ($identityFile) 添加到目标主机。" -ForegroundColor Green
    }
}



# =====================================================================
# 2. 交互式状态检测 (检测是否为交互式终端)
# =====================================================================
$isInteractive = $null -ne $Host.UI.RawUI -and $null -eq $PSSenderInfo
if ($isInteractive) {
    # 检查命令行参数是否包含非交互式、单命令或脚本执行标志
    # 匹配 -Command, -EncodedCommand, -File, -NonInteractive 及其缩写（如 -c, -e, -f, -noni 等）
    foreach ($arg in [Environment]::GetCommandLineArgs()) {
        if ($arg -match '^-(.+)$') {
            $paramName = $Matches[1].ToLower()
            if (
                ("command".StartsWith($paramName) -and $paramName.Length -ge 1) -or
                ("encodedcommand".StartsWith($paramName) -and $paramName.Length -ge 1) -or
                ("file".StartsWith($paramName) -and $paramName.Length -ge 1) -or
                ("noninteractive".StartsWith($paramName) -and $paramName.Length -ge 3)
            ) {
                $isInteractive = $false
                break
            }
        }
    }
}

# 如果是非交互式，直接退出，跳过后续所有仅交互式需要的繁重配置
if (-not $isInteractive) {
    return
}

# =====================================================================
# 3. 仅交互式配置 (模块导入、提示符定制、按键绑定、补全等)
# =====================================================================
Import-Module PSReadLine
Set-PSReadLineOption -MaximumHistoryCount 100000
Import-Module git-aliases -DisableNameChecking
Remove-Item Alias:gcb -Force -ErrorAction SilentlyContinue
Import-Module posh-git -ArgumentList $false,$false,$true  # EnableProxyFunctionExpansion

# Prompt state
$global:_isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
$global:_zellijProcName = [System.Diagnostics.Process]::GetCurrentProcess().ProcessName
$global:_zellijExe = (Get-Command zellij -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source)

function Set-ZellijTitle {
    param([string]$Title)
    if ([string]::IsNullOrWhiteSpace($Title)) { return }
    [Console]::Write("`e]0;$Title`a")
    if ($env:ZELLIJ -and $global:_zellijExe -and $global:_lastZellijTabTitle -ne $Title) {
        $global:_lastZellijTabTitle = $Title
        try {
            $psi = [System.Diagnostics.ProcessStartInfo]::new($global:_zellijExe)
            $psi.ArgumentList.Add('action')
            $psi.ArgumentList.Add('rename-tab')
            $psi.ArgumentList.Add($Title)
            $psi.UseShellExecute = $false
            $psi.CreateNoWindow = $true
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $null = [System.Diagnostics.Process]::Start($psi)
        } catch {}
    }
}

function Get-CommandTitleFromLine {
    param([string]$Line)
    if ([string]::IsNullOrWhiteSpace($Line)) { return $null }
    $errors = $null
    $tokens = [System.Management.Automation.PSParser]::Tokenize($Line, [ref]$errors)
    if (-not $tokens -or $tokens.Count -eq 0) { return $null }

    $idx = 0
    if ($tokens[0].Type -eq 'Operator' -and $tokens[0].Content -in '&', '.') {
        $idx = 1
    }
    if ($idx -ge $tokens.Count) { return $null }

    $tok = $tokens[$idx]
    if ($tok.Type -notin 'Command', 'String', 'CommandArgument') { return $null }

    $name = [System.IO.Path]::GetFileNameWithoutExtension($tok.Content)
    if ([string]::IsNullOrWhiteSpace($name)) { return $null }
    return $name
}

# Custom prompt (Agnoster style)
function prompt {
    $lastOk = $?
    $sep = "`u{E0B0}"  # Powerline separator 

    $path = $executionContext.SessionState.Path.CurrentLocation.Path
    $home_ = $HOME.TrimEnd('\')
    if ($path.StartsWith($home_, [StringComparison]::OrdinalIgnoreCase)) {
        $path = "~" + $path.Substring($home_.Length)
    }

    # path segment: blue(44) on success, red(41) on error
    $pathBg = if ($lastOk) { 44 } else { 41 }
    $seg = "`e[97;${pathBg}m $path `e[0m"

    # git segment (uses posh-git Get-GitStatus for tab completion compatibility)
    $global:GitStatus = Get-GitStatus
    $branch = $global:GitStatus.Branch
    if ($branch) {
        $dirty = $global:GitStatus.HasWorking -or $global:GitStatus.HasIndex
        $ahead = $global:GitStatus.AheadBy
        $behind = $global:GitStatus.BehindBy
        if ($dirty) {
            $gitBg = 43; $gitFg = 30
            $info = "`u{E0A0} $branch `u{00B1}"
        } else {
            $gitBg = 42; $gitFg = 30
            $info = "`u{E0A0} $branch"
        }
        if ([int]$ahead -gt 0)  { $info += " `u{2191}$ahead" }
        if ([int]$behind -gt 0) { $info += " `u{2193}$behind" }
        $seg += "`e[$((${pathBg} - 10));${gitBg}m$sep`e[${gitFg};${gitBg}m $info `e[0m"
        $seg += "`e[$((${gitBg} - 10))m$sep`e[0m"
    } else {
        $seg += "`e[$((${pathBg} - 10))m$sep`e[0m"
    }

    if ($env:ZELLIJ) {
        Set-ZellijTitle -Title $global:_zellijProcName
    }

    $char = if ($global:_isAdmin) { '#' } else { '$' }
    "$seg $char "
}

Remove-Item Alias:ls -Force -ErrorAction SilentlyContinue
function ls { lsd @args }
function ll { lsd -la @args }

if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) {
    Set-PSReadLineOption -EditMode vi
    Set-PSReadLineOption -PredictionSource HistoryAndPlugin
    Set-PSReadLineOption -ViModeIndicator Script -ViModeChangeHandler {
        if ($args[0] -eq 'Command') {
            [Console]::Write("`e[2 q")
        } else {
            [Console]::Write("`e[6 q")
        }
    }
    Set-PSReadLineKeyHandler -Chord Ctrl+p -Function HistorySearchBackward
    Set-PSReadLineKeyHandler -Chord Ctrl+n -Function HistorySearchForward
    Set-PSReadLineKeyHandler -Chord Tab -Function MenuComplete
    Set-PSReadLineKeyHandler -Chord Ctrl+o -Function ClearScreen
    Set-PSReadLineKeyHandler -Chord Ctrl+w BackwardDeleteWord
    Set-PSReadLineOption -Colors @{ "Parameter" = "`e[97;2;3m"; "Operator" = "`e[97;2;3m" }
}

Remove-Item Alias:rm -Force -ErrorAction SilentlyContinue

Invoke-Expression (& { (zoxide init powershell | Out-String) })

function Get-EnvironmentVariablesDialog {
  sudo rundll32 sysdm.cpl,EditEnvironmentVariables
}

Set-Alias envgui Get-EnvironmentVariablesDialog

if (Get-Command scoop -ErrorAction SilentlyContinue) {
    . ([ScriptBlock]::Create((& scoop-search --hook | Out-String)))
}

# git commit --fixup tab completion: show recent commits
$ctx = $ExecutionContext.GetType().GetField('_context', [System.Reflection.BindingFlags]'NonPublic,Instance').GetValue($ExecutionContext)
$poshGitCompleter = $ctx.GetType().GetProperty('NativeArgumentCompleters', [System.Reflection.BindingFlags]'NonPublic,Instance').GetValue($ctx)['git']

$gitCompleterScript = {
    param($wordToComplete, $commandAst, $cursorPosition)
    $tokens = $commandAst.ToString() -split '\s+'
    $hasFixup = $tokens | Where-Object { $_ -match '^--fixup' }
    if ($hasFixup) {
        $prefix = if ($wordToComplete -match '^--fixup=(.*)') { $Matches[1] } elseif ($tokens[-2] -match '^--fixup') { $wordToComplete } else { '' }
        $isEqForm = $wordToComplete -match '^--fixup='
        git log --oneline -30 2>$null | ForEach-Object {
            if ($_ -match '^([0-9a-f]+)\s+(.*)$') {
                $hash = $Matches[1]; $msg = $Matches[2]
                if (-not $prefix -or $hash.StartsWith($prefix) -or $msg -like "*$prefix*") {
                    $val = if ($isEqForm) { "--fixup=$hash" } else { $hash }
                    [System.Management.Automation.CompletionResult]::new($val, "$hash $msg", 'ParameterValue', ' ')
                }
            }
        }
    } elseif ($poshGitCompleter) {
        & $poshGitCompleter $wordToComplete $commandAst $cursorPosition
    }
}.GetNewClosure()

Register-ArgumentCompleter -CommandName git -Native -ScriptBlock $gitCompleterScript

# ==========================================
# !! and !$ History Expansion (Bash-like)
# ==========================================
function Expand-HistoryToken {
    $line = $null
    $cursor = $null
    [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
    
    $beforeCursor = $line.Substring(0, $cursor)
    
    # Expand !! (last command)
    if ($beforeCursor.EndsWith("!!")) {
        $history = [Microsoft.PowerShell.PSConsoleReadLine]::GetHistoryItems()
        if ($history.Count -gt 0) {
            $lastCommand = $history[-1].CommandLine
            [Microsoft.PowerShell.PSConsoleReadLine]::Replace($cursor - 2, 2, $lastCommand)
            return $true
        }
    } 
    # Expand !$ (last argument of last command)
    elseif ($beforeCursor.EndsWith("!$")) {
        $history = [Microsoft.PowerShell.PSConsoleReadLine]::GetHistoryItems()
        if ($history.Count -gt 0) {
            $lastCommand = $history[-1].CommandLine
            $errors = $null
            $tokens = [System.Management.Automation.PSParser]::Tokenize($lastCommand, [ref]$errors)
            $lastToken = if ($tokens.Count -gt 0) { $tokens[-1].Content } else {
                $parts = $lastCommand.Split(' ', [System.StringSplitOptions]::RemoveEmptyEntries)
                if ($parts.Length -gt 0) { $parts[-1] }
            }
            if ($lastToken) {
                [Microsoft.PowerShell.PSConsoleReadLine]::Replace($cursor - 2, 2, $lastToken)
                return $true
            }
        }
    }
    return $false
}

# Bind Tab key: expand if !! or !$, else fallback to original MenuComplete
Set-PSReadLineKeyHandler -Key Tab -BriefDescription "ExpandHistoryOrTabComplete" -ScriptBlock {
    if (-not (Expand-HistoryToken)) {
        [Microsoft.PowerShell.PSConsoleReadLine]::MenuComplete()
    }
}

# Bind Enter key: expand if !! or !$, update Zellij title to running command, then accept line
Set-PSReadLineKeyHandler -Key Enter -BriefDescription "ExpandHistoryOnEnter" -ScriptBlock {
    $null = Expand-HistoryToken
    if ($env:ZELLIJ) {
        $line = $null
        $cursor = $null
        [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
        $cmdTitle = Get-CommandTitleFromLine -Line $line
        if ($cmdTitle) {
            Set-ZellijTitle -Title $cmdTitle
        }
    }
    [Microsoft.PowerShell.PSConsoleReadLine]::AcceptLine()
}

# ==========================================
# Tab 路径补全使用正斜杠 (/) 替代反斜杠 (\)
# ==========================================
if (-not $global:_OrigTabExpansion2) { $global:_OrigTabExpansion2 = $function:TabExpansion2 }
function TabExpansion2 {
    $res = & $global:_OrigTabExpansion2 @args
    for ($i = 0; $i -lt $res.CompletionMatches.Count; $i++) {
        $m = $res.CompletionMatches[$i]
        if ($m.ResultType -in 'ProviderContainer', 'ProviderItem') {
            $text = $m.CompletionText -replace '\\', '/'
            $type = $m.ResultType
            if ($type -eq 'ProviderContainer') {
                if ($text -notmatch '/[''"]?$') {
                    $text = if ($text -match '[''"]$') { $text.Insert($text.Length - 1, '/') } else { "$text/" }
                }
                $type = 'ProviderItem'
            }
            $res.CompletionMatches[$i] = [System.Management.Automation.CompletionResult]::new(
                $text, $m.ListItemText, $type, $m.ToolTip
            )
        }
    }
    $res
}
