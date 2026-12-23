# Claude Code Context Monitor — 桌面悬浮小窗
# 实时显示当前 Claude Code 会话的上下文（context）占用
# 左键拖动移动窗口 / 右键点击关闭
#
# 用法:
#   powershell -NoProfile -ExecutionPolicy Bypass -File context-monitor.ps1
# 参数:
#   -Window         上下文窗口大小（token），默认 1000000（deepseek-v4.1-flash）
#                   Claude 模型请传 200000
#   -RefreshSeconds 刷新间隔（秒），默认 3

param(
    [int]$Window = 1000000,
    [int]$RefreshSeconds = 3
)

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$projRoot = Join-Path $env:USERPROFILE '.claude\projects'

# 读取最近修改的 session transcript，取最后一条 assistant 的 usage
function Get-Context {
    $f = Get-ChildItem -LiteralPath $projRoot -Recurse -Filter *.jsonl -ErrorAction SilentlyContinue |
         Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if (-not $f) { return $null }
    try {
        $fs = [System.IO.File]::Open($f.FullName, 'Open', 'Read', 'ReadWrite')
        $len = $fs.Length
        $take = [Math]::Min([int64]131072, $len)
        $fs.Seek(-$take, 'End') | Out-Null
        $buf = New-Object byte[] ([int]$take)
        $fs.Read($buf, 0, [int]$take) | Out-Null
        $fs.Close()
        $text = [System.Text.Encoding]::UTF8.GetString($buf)
    } catch { return $null }

    $lines = $text -split "`n"
    for ($i = $lines.Length - 1; $i -ge 0; $i--) {
        $l = $lines[$i]
        if ($l -notmatch '"usage"') { continue }
        try {
            $d = $l | ConvertFrom-Json
            if ($d.type -ne 'assistant') { continue }
            if ($d.isSidechain -eq $true) { continue }
            $u = $d.message.usage
            if ($u) {
                $c = [int64]$u.input_tokens + [int64]$u.cache_creation_input_tokens + [int64]$u.cache_read_input_tokens
                if ($c -gt 0) { return $c }
            }
        } catch { }
    }
    return $null
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Claude Context'
$form.FormBorderStyle = 'None'
$form.TopMost = $true
$form.ShowInTaskbar = $false
$form.StartPosition = 'Manual'
$form.Size = [System.Drawing.Size]::new(300, 34)
$form.BackColor = [System.Drawing.Color]::FromArgb(25, 25, 25)

$wa = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
$form.Location = [System.Drawing.Point]::new($wa.Right - 320, $wa.Top + 24)

$label = New-Object System.Windows.Forms.Label
$label.Dock = 'Fill'
$label.TextAlign = 'MiddleLeft'
$label.Padding = New-Object System.Windows.Forms.Padding(10, 0, 0, 0)
$label.Font = New-Object System.Drawing.Font('Consolas', 12, [System.Drawing.FontStyle]::Bold)
$label.ForeColor = [System.Drawing.Color]::LightGreen
$label.Text = 'ctx ...'
$label.Cursor = [System.Windows.Forms.Cursors]::SizeAll
$form.Controls.Add($label)

# 拖动窗口
$script:drag = $false
$script:dragOffset = [System.Drawing.Point]::Empty
$script:formStart = [System.Drawing.Point]::Empty
$label.Add_MouseDown({
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
        $script:drag = $true
        $script:dragOffset = [System.Windows.Forms.Cursor]::Position
        $script:formStart = $form.Location
    }
})
$label.Add_MouseMove({
    if ($script:drag) {
        $cur = [System.Windows.Forms.Cursor]::Position
        $nx = $script:formStart.X + ($cur.X - $script:dragOffset.X)
        $ny = $script:formStart.Y + ($cur.Y - $script:dragOffset.Y)
        $form.Location = [System.Drawing.Point]::new($nx, $ny)
    }
})
$label.Add_MouseUp({ $script:drag = $false })
$label.Add_MouseClick({
    if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Right) { $form.Close() }
})

$update = {
    $c = Get-Context
    if ($null -eq $c) { $label.Text = 'ctx n/a'; return }
    $pct = [Math]::Round($c * 100.0 / $Window)
    $ctxK = [Math]::Round($c / 1000.0, 1)
    $winK = [int]($Window / 1000)
    $hint = ''
    if ($pct -ge 70) { $label.ForeColor = [System.Drawing.Color]::OrangeRed; $hint = ' | COMPACT NOW' }
    elseif ($pct -ge 50) { $label.ForeColor = [System.Drawing.Color]::Orange; $hint = ' | watch' }
    else { $label.ForeColor = [System.Drawing.Color]::LightGreen }
    $label.Text = "ctx ${ctxK}k / ${winK}k ($pct%)$hint"
}

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = $RefreshSeconds * 1000
$timer.Add_Tick($update)
$timer.Start()

& $update

[System.Windows.Forms.Application]::Run($form)