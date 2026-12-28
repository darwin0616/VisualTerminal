# VisualTerminal

給終端機新手用的 Mac app：**不用背指令、不用逐字敲打**，用點選拼塊的方式組出指令，透過 SSH 在遠端伺服器執行，或直接在這台 Mac 的 zsh 執行。

- 不需要 AI 助手：拼塊組出來的指令是確定的，看得到、可以學。
- 先從 SSH 登入開始，接著是 docker 拼塊（查看容器），再用管線拼塊串接 `grep`、`cat`、`sed`… 擷取需要的資訊。
- 擷取到的結果可以：留在畫面上的輸出紀錄、存成 app 內的筆記、存回遠端伺服器的檔案（需確認）、把拼好的指令存起來下次一鍵執行。

> 開發中。目前完成：SSH 核心、SSH 登入畫面、docker 拼塊工作區（管線、輸出紀錄）、「這台 Mac」（本機 zsh）、目錄與說明拼塊、檔案與文字拼塊（共 26 種，記住目前位置）、終端機分頁（⌘T，可同時執行）、dd／od／終端機裝置拼塊（共 29 種，終端機裝置用 pty）、Shell 設定拼塊（共 33 種：別名、set -x、type／which、拆解參數）與執行中的鍵盤輸入（回答 rm -i）、一行多個指令與背景執行（共 38 種：; && || &、sleep）、變數、子 shell 與 PS1 提示字元（共 41 種）、內嵌 $( ) 與 set -u（共 43 種）、歷史紀錄與重複執行（共 45 種，輸出紀錄可以放回拼塊）、萬用字元 * ? [ ] 與刪除前列出符合的檔案、錯誤訊息（2>、2>&1）與保護檔案（noclobber）（共 47 種）、過濾拼塊 cut／tr／comm／tee 與 who、ifconfig（共 53 種）、find／locate／updatedb／gzip／bzip2／date／cal（共 60 種）、正規表示式（grep -G／-E／-P／-w、sed 分組、sed -i、rename g／i／-n、!…:s/舊/新，共 61 種）、script（chmod、./、bash -x、source、參數與執行中輸入，共 63 種）、帳號資訊（whoami、id、w、useradd，共 65 種）。
> 進行中：以 *Linux Fundamentals*（linuxfun）課本的練習題為驗收標準擴充拼塊；第 8～21、23～27 章共 194 題（第 22 章 vi 跳過；第 24、26 章用現有拼塊完成；第 27 章的 su、sudo 先跳過）已能用拼塊完成（[`exercises/`](exercises/)）。

## 開發環境

| 項目 | 版本 |
|---|---|
| Swift | **6.4.2**（Swift 6 語言模式，`SWIFT_STRICT_CONCURRENCY: complete`） |
| Xcode | 27.2（27B52） |
| macOS（開發機） | 27.2.1，Apple M6 |
| 最低支援 | macOS 15 |
| UI | SwiftUI（`@Observable` 狀態管理） |
| 專案產生 | [xcodegen](https://github.com/yonaskolb/XcodeGen)（`App/project.yml`） |

## 使用到的套件

| 套件 | 版本 | 用途 |
|---|---|---|
| [swift-nio-ssh](https://github.com/apple/swift-nio-ssh)（Apple） | 0.15.2 | SSH 連線：密碼登入、伺服器指紋、執行指令 |
| [swift-nio](https://github.com/apple/swift-nio)（Apple） | 2.105.2 | SwiftNIO SSH 的網路底層 |
| swift-crypto、swift-atomics、swift-collections、swift-system、swift-asn1 | 見 `Package.resolved` | 以上兩者的相依套件，全部是 Apple 開源 |

**拼塊沒有用任何特殊套件**：拼塊是用 SwiftUI 自己做的「點選組裝」介面（點積木加入管線、下拉選單填參數），沒有使用 Blockly 或其他拖放函式庫。整個專案唯一的外部依賴是 SSH，因為 macOS 內建的 `ssh` 指令無法直接帶入密碼，所以改用 Apple 開源的 SwiftNIO SSH。

## 專案結構

```
VisualTerminal/
├── Package.swift
├── Sources/
│   ├── VisualTerminalCore/     SSH 核心（Claude 撰寫）
│   │   ├── CommandRunner.swift   「執行一行指令」的共同介面（SSH 與本機）
│   │   ├── SSHConnection.swift   連線、密碼登入、執行指令、即時輸出
│   │   ├── LocalShell.swift      在這台 Mac 用 zsh（登入 shell）執行，停止時結束整條管線
│   │   ├── ShellSession.swift    記住目前位置（cd 延續到之後的指令）、cd -、pushd/popd 目錄堆疊
│   │   ├── KnownHosts.swift      伺服器指紋紀錄（第一次確認、之後比對）
│   │   └── ShellQuote.swift      使用者輸入的引號處理，避免遠端指令注入
│   ├── vt-probe/               指令列工具：測試 SSH 核心
│   ├── vt-model-probe/         指令列工具：拿 App 的 SessionModel 對真實伺服器驗證
│   ├── vt-blocks-probe/        指令列工具：驗證 App 的拼塊指令組裝與工作區
│   ├── vt-local-probe/         指令列工具：驗證「這台 Mac」在本機 zsh 執行
│   ├── VisualTerminalExercises/  linuxfun 課本練習題（題目、操作、檢查方式）
│   └── vt-exercises/           指令列工具：在測試伺服器上執行某一章的練習題
├── Tests/VisualTerminalCoreTests/  引號處理、指紋紀錄、本機 shell 的單元測試
├── App/                        Mac app（畫面由 inkling 撰寫）
│   ├── project.yml
│   └── VisualTerminal/
├── testserver/                 測試用 SSH 伺服器（docker 容器，Debian＋man pages）
├── exercises/                  每一章練習題的驗證結果與拼塊需求
├── prompts/macos-v1.txt        給 inkling 的 system prompt（含 SSH 核心 API 說明）
├── steps/                      每一階段給 inkling 的需求
├── tools/ai_dev.py             inkling 開發迴圈（需求 → 編譯 → 錯誤回饋）
└── evaluation/                 inkling 開發能力評測紀錄
```

## 建置與測試

```bash
# SSH 核心
swift build
swift test

# 測試用 SSH 伺服器（只綁定本機 127.0.0.1:2222，帳號密碼 tester / tester）
docker build -t vt-sshd testserver
docker run -d --name vt-sshd --restart unless-stopped -p 127.0.0.1:2222:22 -v /var/run/docker.sock:/var/run/docker.sock --device /dev/vda:/dev/sda:r --security-opt systempaths=unconfined vt-sshd
.build/debug/vt-probe 127.0.0.1 2222 tester tester "docker ps" --trust

# linuxfun 第 8 章練習題（只對測試伺服器執行；家目錄已有同名檔案時會停止，不會覆蓋）
.build/debug/vt-exercises 8 --trust

# Mac app
cd App && xcodegen generate
xcodebuild -project VisualTerminal.xcodeproj -scheme VisualTerminal -destination 'platform=macOS' build
```

## 安全設計

- **伺服器指紋**：第一次連線顯示 SHA256 指紋請使用者確認並記住；之後指紋不同就中止連線，避免連到冒充的伺服器。紀錄在 `~/Library/Application Support/VisualTerminal/known_hosts.json`。
- **密碼**：不寫入任何檔案或 UserDefaults；「最近的伺服器」只記主機、Port、帳號。
- **這台 Mac**：用 `/bin/zsh -l -c` 在家目錄執行，和 SSH 共用同一套 ShellQuote 引號處理；app 沒有沙盒（需要執行任意指令），因此無法上架 Mac App Store。
- **指令注入**：拼塊裡使用者輸入的文字一律經過 `ShellQuote.quote`，單元測試用 20 種刁鑽字串（`; rm -rf ~`、`$(…)`、反引號、引號…）交給真正的 shell 驗證，還原後都與原字串相同。

## 開發分工與 inkling 評測

這個專案同時用來評測本地模型 **inkling-2-mini**（Ollama）的開發能力：

- **Claude**（Claude Code）：SSH 核心、引號處理、需求撰寫、編譯回饋、程式碼審查、功能驗證。
- **inkling-2-mini**：畫面、拼塊、指令組裝、輸出紀錄。

評測方法與每一階段的完整紀錄（需求原文、每一輪的耗時與 token、編譯錯誤原文、原始回覆、實測項目）在 [`evaluation/`](evaluation/)。

## inkling 評測一覽

| 階段 | 要 inkling 做什麼 | 測試了什麼 | 編譯 | 實測結果 | 功能回饋 | 時間 | 紀錄 |
|---|---|---|---|---|---|---|---|
| 01 | **SSH 登入畫面**：連線表單（主機、Port、帳號、密碼）、第一次連線的指紋確認對話框（暫停等待使用者回答）、錯誤訊息、最近的伺服器（不存密碼）、連線後的 `uname -a` 測試畫面 | 程式碼逐行審查（10 項需求）；UI 自動化實際操作並截圖；接上真實 SSH 伺服器實測 12 項：指紋確認／取消／記住、密碼錯誤、成功連線、清空密碼、最近伺服器、執行指令、中斷、重開仍記得、不存密碼、連不到主機 | 3 輪（2 個小錯誤） | **12/12**；實機操作另發現 3 個介面問題（全形輸入、Port 千分位、Optional 顯示） | 0 次 | 約 12 分鐘 | [01-ssh-login.md](evaluation/01-ssh-login.md) |
| 02 | **docker 拼塊工作區**：10 種拼塊（容器清單、容器日誌、讀取檔案、搜尋、取代、前幾行、後幾行、計算行數、排序、去除重複）、管線編輯、指令預覽、執行與停止、終端機風格的輸出紀錄；修正 01 的 3 個問題 | 指令逐字比對 26 項（含跳脫與參數不完整）；在測試伺服器上實際執行 7 項（含惡意字串注入、sed 特殊字元、stderr）；工作區模型 8 項（執行、停止、20 萬字截斷）；舊問題修正審查；UI 自動化操作並截圖 | 程式一次成功（工具誤抽片段、Ollama 記憶體不足導致迴圈中斷，改手動驗證） | 邏輯 **51/51**；實機另發現漏做「中斷連線」、Tab 欄位黏在一起 | 0 次 | 第 0 輪約 19 分鐘 | [02-docker-blocks.md](evaluation/02-docker-blocks.md) |
| 03 | **這台 Mac**（修改既有檔案）：連線畫面加「這台 Mac」選項、`connectLocal()`、工作區改用共同介面 `CommandRunner`、補上「已連線／中斷連線」工具列 | diff 逐行審查；UI 自動化操作並截圖；本機 zsh 實測 19 項（狀態、不動到最近伺服器與表單、BSD sed/wc、注入、本機 docker、停止時結束整條管線、stderr）；SSH 回歸測試（01 全過、02 51/51） | **1 輪**（一次成功） | **19/19**，SSH 回歸全過；實機發現工具列和標題列重疊（中斷連線點不到），回饋後修好，UI 測試通過 | 1 次 | 約 9 分鐘（6 分 20 秒＋修正 2 分 40 秒） | [03-local-mac.md](evaluation/03-local-mac.md) |
| 04 | **目錄與說明拼塊**（以 linuxfun 第 8 章 18 題為驗收）：分 4 步——04a 7 種新拼塊與指令組裝、04b 工作區接上目前位置與寫入確認、04c 畫面（4 分類面板、參數、工具列目前位置、確認對話框）、04d 回饋 | 用拼塊重組 18 題逐字比對＋在伺服器上實作；邊界情況、管線規則；用 WorkspaceModel 做完 18 題；取消確認、cd 失敗、popd 空堆疊；回歸 58/58、19/19；UI 自動化 | 每步都 **1 輪**（一次成功）；04d 因 Ollama 記憶體不足重試 2 次 | **116/116**，18 題全過；UI 測試發現工具列目前位置慢一步（Claude 規格錯誤），回饋後修好 | 1 次 | 約 36 分鐘（4 步） | [04-directory-blocks.md](evaluation/04-directory-blocks.md) |
| 05 | **檔案／文字拼塊與終端機分頁**（以 linuxfun 第 9、10 章 27 題為驗收）：05a 9 種新拼塊與指令組裝（萬用字元、heredoc、存到檔案）、05b 分頁模型與存到檔案／刪除規則、05c 分頁列與刪除確認、05d 新拼塊的參數畫面 | 用拼塊重組 27 題逐字比對＋在伺服器上實作；邊界情況 38 項、管線規則；用 WorkspaceTabs 做完 27 題（第 10 章第 10 題用兩個分頁跑 tail -f）；分頁行為；回歸 116、67、19；UI 自動化 | 05a **失敗**（4 輪；第 0 輪只差 2 行，修正輪靠刪功能消錯誤，採用第 0 輪＋Claude 補 2 行）；05b～05d 都 **1 輪** | **167/167**，27 題全過；Claude 規格漏洞 1 處（存到檔案本身可移動），補 1 行；UI 測試發現多行指令的提示字元錯位，回饋後修好 | 1 次（2 輪） | 05a 約 80 分鐘、05b～05d 約 16 分鐘 | [05-file-blocks.md](evaluation/05-file-blocks.md) |
| 06 | **dd、od、終端機裝置拼塊**（以 linuxfun 第 11 章 14 題為驗收）：先由 Claude 把 Blocks.swift 拆成 5 個檔案；06a 宣告、06b 指令與管線規則、06c 工作區用 pty 執行、06d 參數畫面、06e 回饋 | 用拼塊重組 14 題逐字比對＋在伺服器上實作；邊界情況 21 項、管線規則；用 WorkspaceTabs 做完 14 題（第 13 題分頁 2 用終端機裝置、分頁 1 送 Hello 過去）；回歸 167、116、70、19；UI 自動化 | 每步都 **1 輪**（一次成功） | **89/89**，14 題全過；Claude 的錯 2 處（第 14 題指令和既有拼塊不一致、區塊大小只能用 Stepper） | 1 次 | 約 28 分鐘（5 步） | [06-device-blocks.md](evaluation/06-device-blocks.md) |
| 07 | **Shell 設定拼塊與鍵盤輸入**（以 linuxfun 第 12 章 18 題為驗收）：Claude 做別名／set -x 的工作階段狀態與 stdin 輸入，並先把 PipelineEditorView 拆成 3 個檔案；07a 宣告、07b 欄位與管線規則、07c 指令、07d 工作區、07e 參數畫面、07f 輸入欄、07g 回饋（自動捲動） | 用拼塊重組 19 個操作逐字比對＋在伺服器上實作；邊界情況 50 項、管線規則；用 WorkspaceTabs 做完 19 個操作（`rm -i` 在輸入欄回答 y）；鍵盤輸入 9 項；回歸 89、167、116、74、19；UI 自動化（截圖 42～49） | 每步都 **1 輪**（一次成功；另有 1 次 Claude 傳錯參數的失敗） | **147/147**，18 題全過；Claude 的錯 3 處（`--context` 傳路徑、單元測試預期值、set -x 輸出順序） | 1 次 | 約 30 分鐘（6 步＋回饋；不含失敗的 70 分鐘） | [07-shell-blocks.md](evaluation/07-shell-blocks.md) |
| 08 | **一行多個指令與背景執行**（以 linuxfun 第 13 章 10 題為驗收）：Claude 做整行執行後取得最後的目錄；08a 宣告、08b sleep、08c 分段與組裝規則、08d 工作區與背景執行、08e 參數畫面、08f 畫面 | 用拼塊重組 10 題逐字比對＋在伺服器上實作；組裝的邊界情況；用 WorkspaceTabs 做完 10 題；背景執行與停止、加入規則；回歸 147、89、167、116、79、19 | 每步都 **1 輪**（一次成功） | **129/129**，10 題全過；審查發現 08c 漏掉 1 條規則（Claude 補上） | 0 次 | 約 41 分鐘（6 步） | [08-line-blocks.md](evaluation/08-line-blocks.md) |
| 09 | **變數、子 shell 與提示字元**（以 linuxfun 第 14 章 11 題為驗收）：Claude 做變數的回報與記住、安全的代入、PS1 展開；09a 宣告、09b 指令、09c 管線規則、09d 工作區、09e 參數畫面、09f 提示字元 | 用拼塊重組 11 題逐字比對＋在伺服器上實作；惡意的值與名稱；用 WorkspaceTabs 做完 11 題；提示字元、子 shell、分頁；回歸 129、147、89、167、116、82、19、12 | 每步都 **1 輪**（一次成功） | **109/109**，11 題全過 | 0 次 | 約 35 分鐘（6 步） | [09-variable-blocks.md](evaluation/09-variable-blocks.md) |
| 10 | **內嵌 $( ) 與 set -u**（以 linuxfun 第 15 章 8 題為驗收）：10a 宣告、10b 接收內嵌的參數、10c 組裝規則、10d 工作區、10e 參數畫面 | 用拼塊重組 8 題逐字比對＋在伺服器上實作；多層內嵌與邊界情況；用 WorkspaceTabs 做完 8 題；回歸 109、129、147、89、167、116、84、19、12 | 每步都 **1 輪**（一次成功） | **92/92**，8 題全過；審查與回歸發現 2 個弄壞既有功能的錯誤（Claude 修正） | 0 次 | 約 36 分鐘（5 步） | [10-embed-blocks.md](evaluation/10-embed-blocks.md) |
| 11 | **歷史紀錄與重複執行**（以 linuxfun 第 16 章 9 題為驗收）：11a 宣告、11b 欄位與操作、11c 工作區、11d 參數畫面與放回拼塊 | 用拼塊重組 9 題逐字比對＋在伺服器上實作；重複寫入與刪除的確認；用 WorkspaceTabs 做完 9 題；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **74/74**，9 題全過；審查與回歸 0 個錯誤 | 0 次 | 約 36 分鐘（4 步） | [11-history-blocks.md](evaluation/11-history-blocks.md) |
| 12 | **萬用字元與刪除前列出檔案**（以 linuxfun 第 17 章 17 題為驗收）：12a 選項與指令、12b 確認之前列出檔案、12c 開關、12d 確認畫面 | 用拼塊重組 17 題逐字比對＋在伺服器上實作；列出的和實際刪除的相同；用 WorkspaceTabs 做完 17 題；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **116/116**，17 題全過；審查與回歸 0 個邏輯錯誤 | 0 次 | 約 40 分鐘（4 步） | [12-wildcard-blocks.md](evaluation/12-wildcard-blocks.md) |
| 13 | **錯誤訊息與保護檔案**（以 linuxfun 第 18 章 6 題為驗收）：13a 宣告、13b 指令、13c 組裝規則、13d 工作區、13e 參數畫面 | 用拼塊重組 6 題逐字比對＋在伺服器上實作；課本 18.2～18.7 的例子；實際導向的結果；用 WorkspaceTabs 做完 6 題；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **95/95**，6 題全過；審查與回歸 0 個邏輯錯誤 | 0 次 | 約 46 分鐘（5 步） | [13-redirect-blocks.md](evaluation/13-redirect-blocks.md) |
| 14 | **過濾拼塊**（以 linuxfun 第 19 章 8 題為驗收）：14a 宣告、14b 指令、14c tee 的確認、14d 參數畫面 | 用拼塊重組 8 題逐字比對＋在伺服器上實作；課本 19.3～19.11 的例子比對輸出；用 WorkspaceTabs 做完 8 題；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **93/93**，8 題全過；審查與回歸 0 個錯誤 | 0 次 | 約 48 分鐘（4 步） | [14-filter-blocks.md](evaluation/14-filter-blocks.md) |
| 15 | **尋找、壓縮、日期拼塊**（以 linuxfun 第 20 章 10 題為驗收）：15a 宣告、15b 指令、15c find 動作的確認、15d 參數畫面 | 用拼塊重組 10 題逐字比對＋在伺服器上實作；壓縮還原；用 WorkspaceTabs 做完 10 題；find 刪除前列出檔案、逐一詢問；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **103/103**（修正後），10 題全過 | 3 處小修正 | 約 74 分鐘（4 步） | [15-tool-blocks.md](evaluation/15-tool-blocks.md) |
| 16 | **正規表示式拼塊**（以 linuxfun 第 21 章例子 11 題為驗收）：16a 宣告、16b 指令、16c 重複執行的取代、16d 參數畫面 | 用拼塊重組 11 題逐字比對＋在伺服器上實作；用 WorkspaceTabs 做完 11 題；取代失敗、只預覽、修改檔案前確認；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **72/72**，11 題全過 | 1 處小修正 | 約 74 分鐘（4 步） | [16-regex-blocks.md](evaluation/16-regex-blocks.md) |
| 17 | **script 拼塊**（以 linuxfun 第 23 章 7 題為驗收）：17a 宣告、17b 指令、17c source 記住變數、17d 參數畫面 | 用拼塊重組 7 題逐字比對＋在伺服器上實作；用 WorkspaceTabs 做完 7 題；source 改變、匯出、移除變數與 cd，管線與直接執行不記住；全部舊驗收重跑 | 每步都 **1 輪**（一次成功） | **68/68**，7 題全過 | 0 次 | 約 73 分鐘（4 步） | [17-script-blocks.md](evaluation/17-script-blocks.md) |
| 18 | **script 的參數與執行中輸入**（以 linuxfun 第 25 章 4 題為驗收）：18a 參數、18b 執行中輸入、18c 參數畫面 | 用拼塊重組 4 題逐字比對＋在伺服器上實作；用 WorkspaceTabs 做完 4 題（read 用鍵盤回答）；全部舊驗收重跑 | 每步都 **1 輪**（一次成功）；原本 3 個檔案一步時 3 次 GPU 記憶體不足 | **107/107**，4 題全過 | 0 次 | 約 44 分鐘（3 步） | [18-script-parameters.md](evaluation/18-script-parameters.md) |
| 19 | **帳號資訊**（以 linuxfun 第 27 章 5 題為驗收，su、sudo 先跳過）：19a 宣告、19b 指令、19c 畫面 | 用拼塊重組 5 題逐字比對＋在伺服器上實作；用 WorkspaceTabs 做完 5 題；全部舊驗收重跑 | 每步都 **1 輪**；19c 因 BlockControls.swift 太大 GPU 記憶體不足 2 次，Claude 拆檔後成功 | **52/52**，5 題全過；UI 測試通過（截圖 119～123，先排除自動化模式要驗證的環境問題） | 1 次（改回被改動的字串） | 約 57 分鐘（3 步） | [19-users.md](evaluation/19-users.md) |
