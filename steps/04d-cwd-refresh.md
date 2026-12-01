【實機回饋】畫面做好了，大部分功能正常，但實際操作時發現一個問題，請修正。**只修改 `WorkspaceModel.swift`**，其他檔案不要動。

## 問題
工具列上的「目前位置」會慢一步才更新：
1. 一開始顯示「目前位置：~」，正確。
2. 用「切換目錄」執行 `cd /etc`：輸出紀錄顯示「目前位置：/etc」，但**工具列還是「目前位置：~」**。
3. 接著執行 `pushd /lib`：輸出紀錄顯示 `/lib /etc`，工具列這時才變成「目前位置：/etc」（應該是 /lib）。

用程式直接讀 `model.cwdDisplay` 的值都是對的，只有畫面沒有跟著更新。

## 已知事實
- `ShellSession` 是一般的 class（**不是** `@Observable`），它的 `cwd`、`displayCwd` 改變時 SwiftUI 不會知道。
- 畫面（WorkspaceView）讀的是 `model.cwdDisplay`。

## 要求
- 讓「目前位置」在 `start()` 成功、以及每次 cd / pushd / popd 執行完（不論成功或失敗）之後，畫面都會立即更新。
- `cwdDisplay` 的名稱與型別（String）不變，其他行為都不要改。

請輸出完整的 `WorkspaceModel.swift`，前一行寫 `// File: WorkspaceModel.swift`。
