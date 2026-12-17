// File: BlockPaletteView.swift
import SwiftUI

struct BlockPaletteView: View {
    let model: WorkspaceModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(BlockCategory.allCases) { category in
                    paletteSection(title: category.title, kinds: BlockKind.allCases.filter { $0.category == category })
                }
                Spacer()
            }
            .padding()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(Color(nsColor: .controlBackgroundColor))
    }

    private func paletteSection(title: String, kinds: [BlockKind]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.headline)
            ForEach(kinds) { kind in
                Button {
                    model.add(kind)
                } label: {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: kind.symbol)
                            .frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(kind.title)
                                    .font(.callout.weight(.medium))
                                if kind.writesFile {
                                    if kind == .remove {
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
                            }
                            Text(kind.summary)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                    .background(Color(nsColor: .textBackgroundColor))
                    .clipShape(RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
    }
}
