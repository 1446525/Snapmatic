//
//  RailRow.swift
//  Snapmatic
//

import SwiftUI

enum RailAccessory {
    case keycap(String)
    case dpad
    case triangle
    case circle
    case feed
}

struct RailRowData: Identifiable {
    let id = UUID()
    let title: String
    let accessory: RailAccessory
    let enabled: Bool
    let action: (() -> Void)?

    init(title: String, accessory: RailAccessory, enabled: Bool = true, action: (() -> Void)? = nil) {
        self.title = title
        self.accessory = accessory
        self.enabled = enabled
        self.action = action
    }
}

struct RailRow: View {
    let row: RailRowData

    var body: some View {
        Button {
            row.action?()
        } label: {
            HStack(spacing: 6) {
                Text(row.title)
                    .font(.system(size: 13, weight: .bold)).fontWidth(.condensed)
                    .kerning(1.6)
                accessory
            }
            .foregroundStyle(row.enabled ? Color.white : Color(white: 0.52))
            .shadow(color: .black.opacity(0.85), radius: 1.5, x: 0, y: 1)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!row.enabled)
    }

    @ViewBuilder
    private var accessory: some View {
        switch row.accessory {
        case .keycap(let text):
            Text(text)
                .font(.system(size: 9, weight: .heavy)).fontWidth(.condensed)
                .foregroundStyle(row.enabled ? Color.black : Color(white: 0.75))
                .padding(.horizontal, 3)
                .padding(.vertical, 1)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(row.enabled ? Color(white: 0.88) : Color(white: 0.32))
                )
        case .dpad:
            Image(systemName: "dpad")
                .font(.system(size: 10, weight: .bold))
        case .triangle:
            Image(systemName: "triangle")
                .font(.system(size: 10, weight: .bold))
        case .circle:
            Image(systemName: "circle")
                .font(.system(size: 10, weight: .bold))
        case .feed:
            Image(systemName: "bubble.left.and.bubble.right")
                .font(.system(size: 10, weight: .bold))
        }
    }
}
