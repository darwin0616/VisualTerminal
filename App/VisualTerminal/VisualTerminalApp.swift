// File: VisualTerminalApp.swift
import SwiftUI

@main
struct VisualTerminalApp: App {
    @State private var session = SessionModel()

    // 【Claude 修正】關掉 macOS 的自動替換（第 25 章截圖發現）：輸入文字裡的 " ' 會被換成 “ ” ‘ ’、-- 換成 —，
    // 打出來的 script 或指令就壞了（bash 不認得彎引號）。寫在這個 App 自己的設定，比系統設定優先，不影響其他 App
    init() {
        for key in ["NSAutomaticQuoteSubstitutionEnabled", "NSAutomaticDashSubstitutionEnabled",
                    "NSAutomaticTextReplacementEnabled", "NSAutomaticSpellingCorrectionEnabled"] {
            UserDefaults.standard.set(false, forKey: key)
        }
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
        }
        .defaultSize(width: 900, height: 600)
    }
}
