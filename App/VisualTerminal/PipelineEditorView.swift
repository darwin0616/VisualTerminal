// File: PipelineEditorView.swift
import SwiftUI

struct PipelineEditorView: View {
    let model: WorkspaceModel

    @State private var previousCount = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("拼塊")
                    .font(.headline)
                Spacer()
                Button("清空拼塊") { model.clearBlocks() }
                    .disabled(model.blocks.isEmpty)
                    .accessibilityIdentifier("clearBlocksButton")
            }

            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 4) {
                        ForEach(Array(model.blocks.enumerated()), id: \.element.id) { index, block in
                            BlockCard(block: block, index: index, model: model)
                                .id(block.id)
                            if index < model.blocks.count - 1 {
                                let next = model.blocks[index + 1]
                                let hideArrow = block.kind.isConnector || block.kind == .background
                                    || next.kind.isConnector || next.kind == .background
                                    || next.kind == .errorOutput
                                if !hideArrow {
                                    Image(systemName: "arrow.down")
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onChange(of: model.blocks.count) { _, newCount in
                    if newCount > previousCount, let last = model.blocks.last {
                        proxy.scrollTo(last.id, anchor: .bottom)
                    }
                    previousCount = newCount
                }
            }

            Divider()

            HStack(alignment: .center, spacing: 12) {
                Text(model.command ?? "請完成拼塊設定")
                    .font(.system(.callout, design: .monospaced))
                    .textSelection(.enabled)
                    .foregroundStyle(model.command == nil ? .secondary : .primary)
                    .lineLimit(2)
                    .truncationMode(.middle)
                    .frame(maxWidth: .infinity, alignment: .leading)

                if model.isRunning {
                    Button("停止") { model.stop() }
                        .keyboardShortcut(.return, modifiers: [.command])
                } else {
                    Button("執行") { model.run() }
                        .keyboardShortcut(.return, modifiers: [.command])
                        .disabled(!model.canRun)
                }
            }
        }
        .padding()
        .onAppear { previousCount = model.blocks.count }
    }
}
