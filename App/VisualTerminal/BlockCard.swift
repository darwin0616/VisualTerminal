// File: BlockCard.swift
// 管線中的一張拼塊卡片：標題列（名稱、寫入標籤、上移下移、刪除）與欄位綁定用的小工具；各拼塊的參數畫面在 BlockControls.swift
import SwiftUI

struct BlockCard: View {
    let block: Block
    let index: Int
    let model: WorkspaceModel

    func setField<T>(_ keyPath: WritableKeyPath<Block, T>, _ value: T) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i][keyPath: keyPath] = value
    }

    func binding<T>(_ keyPath: WritableKeyPath<Block, T>) -> Binding<T> {
        Binding(
            get: { model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath] },
            set: { setField(keyPath, $0) }
        )
    }

    func setColumns(_ cols: [ContainerColumn]) {
        guard let i = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[i].columns = cols
    }

    func pathsBinding(_ i: Int) -> Binding<String> {
        Binding(
            get: {
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return block.paths[safe: i] ?? "" }
                return model.blocks[bi].paths[i]
            },
            set: { newValue in
                guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }),
                      i < model.blocks[bi].paths.count else { return }
                model.blocks[bi].paths[i] = newValue
            }
        )
    }

    func removePath(_ i: Int) {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        guard model.blocks[bi].paths.count > 1, i < model.blocks[bi].paths.count else { return }
        model.blocks[bi].paths.remove(at: i)
    }

    func addPath() {
        guard let bi = model.blocks.firstIndex(where: { $0.id == block.id }) else { return }
        model.blocks[bi].paths.append("")
    }

    func intFieldBinding(_ keyPath: WritableKeyPath<Block, Int>, range: ClosedRange<Int>) -> Binding<String> {
        Binding(
            get: {
                let current = model.blocks.first(where: { $0.id == block.id })?[keyPath: keyPath] ?? block[keyPath: keyPath]
                return String(current)
            },
            set: { newValue in
                let digits = newValue.filter(\.isNumber)
                guard let n = Int(digits) else { return }
                setField(keyPath, min(max(n, range.lowerBound), range.upperBound))
            }
        )
    }

    @ViewBuilder
    func pathList(_ placeholder: String, addTitle: String = "加入路徑") -> some View {
        ForEach(Array(block.paths.enumerated()), id: \.offset) { i, _ in
            HStack {
                TextField(placeholder, text: pathsBinding(i))
                    .textFieldStyle(.roundedBorder)
                Button {
                    removePath(i)
                } label: {
                    Image(systemName: "minus.circle")
                }
                .disabled(block.paths.count <= 1)
                .help("刪除這一列")
            }
        }
        Button {
            addPath()
        } label: {
            Label(addTitle, systemImage: "plus.circle")
        }
        .buttonStyle(.borderless)
        if block.hasWildcardPath {
            Toggle("展開萬用字元（* 任意文字、? 一個字元、[0-9] 其中一個字元）", isOn: binding(\.expandWildcards))
            if !block.expandWildcards {
                Text("不展開：* ? [ ] 當成檔名裡的一般字元。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: block.kind.symbol)
                Text(block.kind.title)
                    .font(.headline)
                if block.kind.writesFile {
                    if block.kind == .remove {
                        Text("刪除")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.red.opacity(0.3), in: Capsule())
                    } else {
                        Text("寫入")
                            .font(.caption2)
                            .padding(.horizontal, 4)
                            .padding(.vertical, 1)
                            .background(.yellow.opacity(0.3), in: Capsule())
                    }
                }
                Spacer()
                if block.kind.category == .filter {
                    Button { model.move(block.id, up: true) } label: {
                        Image(systemName: "chevron.up")
                    }
                    .disabled(!model.canMove(block.id, up: true))
                    .help("上移")
                    Button { model.move(block.id, up: false) } label: {
                        Image(systemName: "chevron.down")
                    }
                    .disabled(!model.canMove(block.id, up: false))
                    .help("下移")
                }
                Button(role: .destructive) { model.remove(block.id) } label: {
                    Image(systemName: "trash")
                }
                .help("刪除")
            }

            controls
        }
        .padding(10)
        .background(
            block.kind.isConnector || block.kind == .background
                ? Color.accentColor.opacity(0.15)
                : Color(nsColor: .textBackgroundColor)
        )
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

private extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
