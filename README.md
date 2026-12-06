# cw-win

`cw` for Windows PowerShell：在終端機中瀏覽 Claude Code 的工具（skills、agents、commands、hooks、plugins…）。

對應 macOS 上的 `ccview`（[ccview](https://github.com/ayii0111/ccview)），以 `bun build --compile` 編譯成單一 `cw.exe`。

## 需求

- Windows 10 x64 以上，Windows PowerShell 5.1 或 PowerShell 7
- 不需要另外安裝執行環境（`cw.exe` 已內含 Bun runtime）

## 安裝

一鍵安裝：

```powershell
irm https://raw.githubusercontent.com/ayii0111/cw-win/main/install.ps1 | iex
```

或先下載、檢視內容後再執行：

```powershell
irm https://raw.githubusercontent.com/ayii0111/cw-win/main/install.ps1 -OutFile install.ps1
# 使用者自行檢視內容
.\install.ps1
```

> 若 `.\install.ps1` 出現「已停用指令碼執行」，改用 `powershell -ExecutionPolicy Bypass -File .\install.ps1`。

安裝完成後，目前視窗可以直接使用 `cw`；其他已開啟的視窗要重開才會生效。重新執行安裝指令即可更新到最新版。

## 使用

```powershell
cw                      # 瀏覽全域與當前專案的工具
cw --project D:\proj    # 指定專案目錄
```

功能說明見 [ccview](https://github.com/ayii0111/ccview)。

## 移除

```powershell
irm https://raw.githubusercontent.com/ayii0111/cw-win/main/uninstall.ps1 | iex
```

## 安裝了什麼

- 檔案放在 `%LOCALAPPDATA%\cc-win-tools\`，指令在共用的 `bin\` 資料夾（cl / cc / cr / cw / cs 共用）
- 把 `bin\` 加進使用者 PATH，**不會**修改 PowerShell 設定檔（`$PROFILE`）
- 若執行原則（execution policy）不允許執行本機 `.ps1`，會把 CurrentUser 範圍設為 `RemoteSigned`
- 移除時只刪除本工具的檔案；`bin\` 清空後才會從 PATH 移除。執行原則不會改回

## 指令名稱衝突

Windows 的 PATH 一律是「系統 PATH 在前、使用者 PATH 在後」。若系統 PATH 中已有同名程式（例如 MinGW 的 `cc.exe`），會優先執行那個程式，安裝時會顯示警告。遇到這種情況，可用完整路徑執行 `& "$env:LOCALAPPDATA\cc-win-tools\bin\cw.exe"`，或把衝突程式所在的資料夾從系統 PATH 移除。

## 發佈新版本

`cw.exe` 由 GitHub Actions 從 [ccview](https://github.com/ayii0111/ccview) 原始碼編譯：

```sh
git tag v1.0.1 && git push origin v1.0.1
```

推送 `v*` 標籤後會編譯 `cw.exe`、發佈 release，並在 Windows 上測試安裝。已安裝的使用者重新執行安裝指令即可更新。
