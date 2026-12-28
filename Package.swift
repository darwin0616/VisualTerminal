// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VisualTerminal",
    platforms: [.macOS(.v15)],
    products: [
        .library(name: "VisualTerminalCore", targets: ["VisualTerminalCore"]),
        .library(name: "VisualTerminalExercises", targets: ["VisualTerminalExercises"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-nio-ssh.git", from: "0.15.2"),
        .package(url: "https://github.com/apple/swift-nio.git", from: "2.105.0"),
    ],
    targets: [
        .target(name: "VisualTerminalCore", dependencies: [
            .product(name: "NIOSSH", package: "swift-nio-ssh"),
            .product(name: "NIOCore", package: "swift-nio"),
            .product(name: "NIOPosix", package: "swift-nio"),
        ]),
        // 指令列小工具：用來測試 SSH 核心（連線、執行、讀輸出）
        .executableTarget(name: "vt-probe", dependencies: ["VisualTerminalCore"]),
        // 驗證 App 的 SessionModel（符號連結到 App/VisualTerminal/SessionModel.swift）
        .executableTarget(name: "vt-model-probe", dependencies: ["VisualTerminalCore"]),
        // 驗證 App 的 Blocks / WorkspaceModel（符號連結）
        .executableTarget(name: "vt-blocks-probe", dependencies: ["VisualTerminalCore"]),
        // 驗證「這台 Mac」：SessionModel.connectLocal 與 WorkspaceModel 在本機 zsh 執行（符號連結）
        .executableTarget(name: "vt-local-probe", dependencies: ["VisualTerminalCore"]),
        // linuxfun 課本的練習題（題目、操作、檢查方式）；之後也用來驗收拼塊
        .target(name: "VisualTerminalExercises", dependencies: ["VisualTerminalCore"]),
        // 執行練習題：vt-exercises 8|9|10 [--trust] [--markdown 檔案]
        .executableTarget(name: "vt-exercises", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收拼塊：用 App 的拼塊檔（Block*.swift、Pipeline.swift，符號連結）重組練習題並執行
        .executableTarget(name: "vt-exercise-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 9、10 章的檔案／文字拼塊與終端機分頁（Blocks／WorkspaceModel／WorkspaceTabs 符號連結）
        .executableTarget(name: "vt-file-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 11 章的 dd／od／終端機裝置拼塊與工作區的終端機模式（符號連結）
        .executableTarget(name: "vt-device-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        .executableTarget(name: "vt-shell-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        .executableTarget(name: "vt-line-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 14 章的變數、子 shell 拼塊與 PS1 提示字元（符號連結）
        .executableTarget(name: "vt-variable-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 15 章的內嵌 $( ) 與檢查變數拼塊（符號連結）
        .executableTarget(name: "vt-embed-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 16 章的歷史紀錄與重複執行（符號連結）
        .executableTarget(name: "vt-history-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 17 章的萬用字元（符號連結）
        .executableTarget(name: "vt-wildcard-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 18 章的導向（符號連結）
        .executableTarget(name: "vt-redirect-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 19 章的過濾拼塊（符號連結）
        .executableTarget(name: "vt-filter-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 20 章的尋找、壓縮、日期、月曆拼塊（符號連結）
        .executableTarget(name: "vt-tool-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 21 章的正規表示式選項（符號連結）
        .executableTarget(name: "vt-regex-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 23 章的 script 拼塊（符號連結）
        .executableTarget(name: "vt-script-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        // 驗收第 27 章的帳號拼塊（符號連結）
        .executableTarget(name: "vt-user-blocks", dependencies: ["VisualTerminalCore", "VisualTerminalExercises"]),
        .testTarget(name: "VisualTerminalCoreTests", dependencies: ["VisualTerminalCore"]),
    ]
)
