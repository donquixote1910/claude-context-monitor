# Claude Code statusLine — 在终端版 Claude Code 的底部状态栏显示 context 占用
# 用法: 在 ~/.claude/settings.json 里加:
#   "statusLine": {
#     "type": "command",
#     "command": "powershell -NoProfile -ExecutionPolicy Bypass -File C:\\path\\to\\statusline.ps1"
#   }
# 注意: 此功能仅终端版(CLI)生效, VSCode 扩展面板不渲染 statusLine

$ErrorActionPreference = 'SilentlyContinue'

$raw = [Console]::In.ReadToEnd()
if (-not $raw) { Write-Output 'ctx n/a'; exit 0 }

try { $j = $raw | ConvertFrom-Json } catch { Write-Output 'ctx n/a'; exit 0 }

$tp = $j.transcript_path
if (-not $tp) { Write-Output 'ctx n/a'; exit 0 }
if ($tp.StartsWith('~')) { $tp = Join-Path $env:USERPROFILE ($tp.Substring(1).TrimStart('\', '/')) }
if (-not (Test-Path -LiteralPath $tp)) { Write-Output 'ctx n/a'; exit 0 }

try {
    $fs = [System.IO.File]::Open($tp, 'Open', 'Read', 'ReadWrite')
    $len = $fs.Length
    $take = [Math]::Min([int64]131072, $len)
    $fs.Seek(-$take, 'End') | Out-Null
    $buf = New-Object byte[] ([int]$take)
    $fs.Read($buf, 0, [int]$take) | Out-Null
    $fs.Close()
    $text = [System.Text.Encoding]::UTF8.GetString($buf)
} catch { Write-Output 'ctx n/a'; exit 0 }

$ctx = -1
foreach ($l in ($text -split "`n")) {
    if ($l -notmatch '"usage"') { continue }
    try {
        $d = $l | ConvertFrom-Json
        if ($d.type -ne 'assistant') { continue }
        if ($d.isSidechain -eq $true) { continue }
        $u = $d.message.usage
        if ($u) {
            $c = [int64]$u.input_tokens + [int64]$u.cache_creation_input_tokens + [int64]$u.cache_read_input_tokens
            if ($c -gt 0) { $ctx = $c }
        }
    } catch { }
}

if ($ctx -lt 0) { Write-Output 'ctx n/a'; exit 0 }

# 窗口大小: deepseek-v4.1-flash = 1M; Claude = 200000 (改这里)
$window = 1000000
$pct = [Math]::Round($ctx * 100.0 / $window)
$ctxK = [Math]::Round($ctx / 1000.0, 1)
$winK = [int]($window / 1000)

if ($pct -ge 70) { $colorCode = '31'; $hint = ' | COMPACT NOW' }
elseif ($pct -ge 50) { $colorCode = '33'; $hint = ' | watch' }
else { $colorCode = '32'; $hint = '' }

$clean = "ctx ${ctxK}k / ${winK}k ($pct%)$hint"
$esc = [char]27
Write-Output ($esc + '[' + $colorCode + 'm' + $clean + $esc + '[0m')