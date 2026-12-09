// File: WorkspaceTabs.swift
import Foundation
import VisualTerminalCore

/// 工作區的終端機分頁。每個分頁是一個 WorkspaceModel：有自己的工作階段（目前位置）、拼塊與紀錄；
/// 所有分頁共用同一條連線，可以同時執行（例如分頁 2 的 tail -f 執行中，分頁 1 照常執行）。
@MainActor
@Observable
final class WorkspaceTabs {
    private(set) var tabs: [WorkspaceModel]
    var selectedID: UUID
    private let connection: any CommandRunner
    private var nextNumber = 2

    var selected: WorkspaceModel {
        tabs.first { $0.id == selectedID } ?? tabs[0]
    }

    var anyRunning: Bool {
        tabs.contains { $0.isRunning }
    }

    init(connection: any CommandRunner) {
        self.connection = connection
        let first = WorkspaceModel(connection: connection)
        first.title = "終端機 1"
        self.tabs = [first]
        self.selectedID = first.id
    }

    func startFirst() async {
        await tabs[0].start()
    }

    @discardableResult
    func addTab() async -> WorkspaceModel {
        let number = nextNumber
        nextNumber += 1
        let tab = WorkspaceModel(connection: connection)
        tab.title = "終端機 \(number)"
        tabs.append(tab)
        selectedID = tab.id
        await tab.start()
        return tab
    }

    func close(_ id: UUID) {
        guard tabs.count > 1 else { return }
        guard let index = tabs.firstIndex(where: { $0.id == id }) else { return }
        let tab = tabs[index]
        if tab.isRunning {
            tab.stop()
        }
        let wasSelected = (selectedID == id)
        tabs.remove(at: index)
        if wasSelected {
            let newIndex = min(index, tabs.count - 1)
            selectedID = tabs[newIndex].id
        }
    }

    func select(_ id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else { return }
        selectedID = id
    }
}
