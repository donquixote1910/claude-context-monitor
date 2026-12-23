# Claude Context Monitor

一个 Windows 桌面悬浮小窗，实时显示 **Claude Code** 当前对话的上下文（context）占用。

```
┌───────────────────────────────┐
│ ctx 245.8k / 1000k (25%)      │
└───────────────────────────────┘
```

## 为什么做这个

- Claude Code 的 `statusLine` 在 **VSCode 扩展面板里不显示**（扩展没渲染它，只有终端版才有）
- 用第三方模型（如 DeepSeek 1M 窗口）时，Claude Code 内置的百分比按 Claude 的 200k 算，**不准**
- 需要提前知道"快满了没有"，好在合适的时机手动 `/compact`

## 特性

- **零依赖** — 只用 Windows 自带的 PowerShell + WinForms，不用装任何东西
- **置顶悬浮** — 固定在屏幕右上角，可拖动，右键点击关闭
- 每 3 秒自动刷新
- **自动跟随最近活跃的会话** — 切到哪个对话，就显示哪个对话的数据
- 颜色阈值：绿 → 橙（≥50%，`watch`）→ 红（≥70%，`COMPACT NOW`）

## 用法

1. 下载/克隆本仓库
2. **双击 `start.vbs`**（无窗口启动，不会闪黑框）
3. 出现小黑条，开始显示 → 完成

> `start.bat` 是备选启动方式（方便加参数用），但双击时会闪一个 cmd 黑框。

想让开机自启：把 `start.vbs` 的快捷方式放到
`Win + R` → 输入 `shell:startup` 打开的文件夹里。

### 参数

`context-monitor.ps1` 支持两个参数：

```powershell
# 默认窗口 1M（deepseek-v4.1-flash）；用 Claude 模型改成 200000
powershell -File context-monitor.ps1 -Window 200000
# 刷新间隔（秒，默认 3）
powershell -File context-monitor.ps1 -RefreshSeconds 5
```

（也可以在 start.bat 后面直接加参数，例如 `start.bat -Window 200000`）

### 改颜色阈值

在 `context-monitor.ps1` 里的 `$update` 块：

```powershell
if ($pct -ge 70) { ... }        # 红色
elseif ($pct -ge 50) { ... }    # 橙色
```

## 原理

Claude Code 把每个会话的 transcript 存在：

```
%USERPROFILE%\.claude\projects\<project>\<session>.jsonl
```

脚本每 3 秒：
1. 找 `projects\*\*.jsonl` 里**最近修改**的那个
2. 读文件尾部 128KB，找最后一条 `type=assistant` 且带 `message.usage` 的记录
3. `context = input_tokens + cache_creation_input_tokens + cache_read_input_tokens`
4. 除以窗口大小，显示百分比

只读文件尾部 → 大 transcript 也不会卡。

## 可选：终端版 statusline

`statusline.ps1` 是同一套逻辑的 **Claude Code 原生 statusLine** 版本（终端版 CLI 用）。
在 `~/.claude/settings.json` 里加：

```json
{
  "statusLine": {
    "type": "command",
    "command": "powershell -NoProfile -ExecutionPolicy Bypass -File C:\\path\\to\\statusline.ps1"
  }
}
```

⚠️ 仅终端版生效；VSCode 扩展面板不显示（所以才有上面的悬浮窗）。

## 注意事项

- **Windows only**（用了 WinForms）
- 需要 PowerShell 5.1+（Windows 10/11 自带）
- 如果同时开着多个 Claude Code 会话，显示的是**最近有写入**的那个
- 窗口关闭：右键点击小窗
- 它不改变 Claude Code 的自动压缩机制，只是一个"看得见"的表

## License

MIT