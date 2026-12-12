import SwiftUI

struct PercentRing: View {
    var percent: Double
    var size: CGFloat = 86
    var lineWidth: CGFloat = 8
    var color: Color = Theme.accent
    var caption: String = "整体进度"

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.card2, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: max(0.005, min(1, percent)))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: 0) {
                    Text("\(Int((percent * 100).rounded()))")
                        .font(.system(size: size * 0.27, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.text)
                    Text("%")
                        .font(.system(size: size * 0.14, weight: .bold, design: .rounded))
                        .foregroundColor(Theme.text)
                }
                Text(caption)
                    .font(.system(size: max(8, size * 0.10)))
                    .foregroundColor(Theme.dim)
            }
        }
        .frame(width: size, height: size)
    }
}

struct SectionHeader: View {
    var title: String
    var trailing: String = ""

    var body: some View {
        HStack {
            Text(title)
                .font(.system(size: 13, weight: .bold))
                .foregroundColor(Theme.sub)
            Spacer()
            if !trailing.isEmpty {
                Text(trailing)
                    .font(.system(size: 11))
                    .foregroundColor(Theme.dim)
            }
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }
}

struct BranchChip: View {
    var branch: String
    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "arrow.triangle.branch")
                .font(.system(size: 8, weight: .bold))
            Text(branch)
                .font(.system(size: 10, weight: .medium))
                .lineLimit(1)
        }
        .foregroundColor(Theme.sub)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(Theme.card2)
        .clipShape(Capsule())
    }
}

struct TagChip: View {
    var text: String
    var color: Color
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .bold))
            .foregroundColor(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 3)
            .background(color.opacity(0.12))
            .clipShape(Capsule())
    }
}

struct LogTail: View {
    var text: String
    var lines: Int = 2

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            ForEach(Array(split.prefix(lines).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundColor(Theme.logText)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .background(Theme.logBg)
        .clipShape(RoundedRectangle(cornerRadius: 11, style: .continuous))
    }

    private var split: [String] {
        text.components(separatedBy: "\n").filter { !$0.isEmpty }
    }
}

struct EmptyHint: View {
    var icon: String
    var title: String
    var subtitle: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 26))
                .foregroundColor(Theme.dim)
            Text(title)
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(Theme.text)
            Text(subtitle)
                .font(.system(size: 11))
                .foregroundColor(Theme.sub)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
        .card(padding: 16)
    }
}
