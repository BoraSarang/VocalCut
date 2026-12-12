import SwiftUI

// MARK: - Job row
//
// One row of the queue / results lists. Grid mirrors the mockup:
// 38 pt badge · flexible name column · 216 pt status column · 132 pt actions.

struct JobRow: View {
    let job: Job
    var onPreview: (() -> Void)?
    var onTrim: (() -> Void)?

    @Environment(AppModel.self) private var model

    var body: some View {
        HStack(spacing: 14) {
            badge

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(job.fileName)
                        .font(Theme.rowName)
                        .foregroundStyle(Theme.ink)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if !job.fileExtension.isEmpty {
                        Text(job.fileExtension)
                            .font(Theme.mono)
                            .foregroundStyle(Theme.ink3)
                    }
                }
                Text(detail)
                    .font(Theme.meta)
                    .foregroundStyle(detailColor)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            statusColumn
                .frame(width: 216, alignment: .leading)

            actions
                .frame(width: 132, alignment: .trailing)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .frame(minHeight: Theme.rowHeight)
        .contentShape(Rectangle())
    }

    // MARK: Badge

    private var badge: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(badgeFill)
            badgeContent
        }
        .frame(width: 38, height: 38)
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(badgeBorder, lineWidth: 1)
        )
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private var badgeContent: some View {
        switch job.state {
        case .waiting:
            Image(systemName: "clock")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Theme.ink3)
        case .running(let pct, _, _):
            Text(String(format: "%.0f", pct * 100))
                .font(.system(size: 11, weight: .bold, design: .monospaced))
                .foregroundStyle(Theme.ink)
        case .cancelling:
            ProgressView()
                .controlSize(.mini)
        case .done:
            Image(systemName: "checkmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.green)
        case .failed:
            Image(systemName: "exclamationmark")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(Theme.accent)
        case .cancelled:
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(Theme.ink3)
        }
    }

    private var badgeFill: Color {
        switch job.state {
        case .waiting: return Theme.softFill
        case .running: return Theme.accentSoft
        case .cancelling: return Theme.softFill
        case .done: return Theme.greenSoft
        case .failed: return Theme.accentSoft
        case .cancelled: return Theme.softFill
        }
    }

    private var badgeBorder: Color {
        switch job.state {
        case .running, .failed: return Theme.accentLine
        case .done: return Theme.greenLine
        default: return Theme.line
        }
    }

    // MARK: Status column

    @ViewBuilder
    private var statusColumn: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text(statusLabel)
                    .font(Theme.eyebrow)
                    .tracking(0.9)
                    .textCase(.uppercase)
                    .foregroundStyle(statusColor)
                Spacer(minLength: 0)
                trailingNote
            }

            switch job.state {
            case .running:
                ThinProgressBar(fraction: progressFraction)
            case .cancelling:
                ThinProgressBar(fraction: 1)
            case .done:
                Text(elapsedLabel)
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink3)
            default:
                Rectangle()
                    .fill(Theme.track)
                    .frame(height: 4)
                    .clipShape(Capsule())
            }
        }
    }

    private var progressFraction: Double {
        if case .running(let pct, _, _) = job.state { return pct }
        return 0
    }

    @ViewBuilder
    private var trailingNote: some View {
        switch job.state {
        case .running(let pct, _, let eta):
            HStack(spacing: 6) {
                Text(String(format: "%.0f%%", pct * 100))
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink2)
                if let eta, eta > 0 {
                    Text(L("job.eta", Format.elapsed(Double(eta))))
                        .font(Theme.mono)
                        .foregroundStyle(Theme.ink3)
                }
            }
        case .cancelling:
            Text(L("job.cancelling"))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink3)
        case .done:
            Text(L("status.stems", Int64(job.result?.stems.count ?? 0)))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
        default:
            EmptyView()
        }
    }

    // MARK: Actions

    @ViewBuilder
    private var actions: some View {
        HStack(spacing: 6) {
            switch job.state {
            case .waiting:
                Button(L("action.trim")) { onTrim?() }
                    .buttonStyle(GhostButtonStyle(tiny: true))
                    .disabled(onTrim == nil)
                Button(L("action.cancel")) { model.cancel(job) }
                    .buttonStyle(GhostButtonStyle(tiny: true))

            case .running:
                Button(L("action.cancel")) { model.cancel(job) }
                    .buttonStyle(GhostButtonStyle(tiny: true))

            case .cancelling:
                Button(L("job.cancelling")) {}
                    .buttonStyle(GhostButtonStyle(tiny: true))
                    .disabled(true)

            case .done:
                Button(L("action.preview")) {
                    if let onPreview { onPreview() } else { model.preview(job) }
                }
                .buttonStyle(GhostButtonStyle(tiny: true))
                Button {
                    model.reveal(job)
                } label: {
                    Image(systemName: "folder")
                        .font(.system(size: 11, weight: .semibold))
                }
                .buttonStyle(RoundIconButtonStyle())
                .help(L("titlebar.openOutput"))

            case .failed, .cancelled:
                Button(L("action.remove")) { model.remove(job) }
                    .buttonStyle(GhostButtonStyle(tiny: true))
            }
        }
    }

    // MARK: Text

    private var detail: String {
        switch job.state {
        case .waiting:
            var text = L(
                "job.queuedDetail",
                job.sizeLabel,
                L((job.result?.preset ?? model.settings.preset).titleKey)
            )
            text += trimNote
            return text
        case .running(let pct, _, let eta):
            var text = L("job.progress", String(format: "%.0f%%", pct * 100))
            if let eta, eta > 0 {
                text += " · " + L("job.eta", Format.elapsed(Double(eta)))
            }
            return text
        case .cancelling:
            return L("job.cancelling")
        case .done:
            let result = job.result
            return L(
                "job.doneDetail",
                Int64(result?.stems.count ?? 0),
                (result?.format ?? model.settings.format).label,
                Int64(result?.depth ?? model.settings.depth),
                model.rateText
            ) + trimNote
        case .failed(let message):
            return L("job.errorDetail", message)
        case .cancelled:
            return L("job.cancelDetail")
        }
    }

    private var trimNote: String {
        guard let range = job.trimRange else { return "" }
        return " · " + L("job.trimmed", range.label)
    }

    private var detailColor: Color {
        switch job.state {
        case .failed: return Theme.accentInk
        case .cancelled: return Theme.ink3
        default: return Theme.ink2
        }
    }

    private var statusLabel: String {
        switch job.state {
        case .waiting: return L("job.waiting")
        case .running: return L("status.working")
        case .cancelling: return L("job.cancelling")
        case .done: return L("job.done")
        case .failed: return L("job.failed")
        case .cancelled: return L("job.cancelled")
        }
    }

    private var statusColor: Color {
        switch job.state {
        case .waiting, .cancelled: return Theme.ink3
        case .running, .cancelling: return Theme.accentInk
        case .done: return Theme.green
        case .failed: return Theme.accent
        }
    }

    private var elapsedLabel: String {
        guard let elapsed = job.result?.elapsed else { return "–" }
        return Format.elapsed(elapsed)
    }
}

// MARK: - Row list (hairlines between rows only)

struct JobRowList: View {
    let jobs: [Job]
    var onPreview: ((Job) -> Void)?
    var onTrim: ((Job) -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(jobs.enumerated()), id: \.element.id) { index, job in
                if index > 0 {
                    Rectangle()
                        .fill(Theme.line)
                        .frame(height: 1)
                        .padding(.leading, 68)
                }
                JobRow(
                    job: job,
                    onPreview: onPreview.map { handler in { handler(job) } },
                    onTrim: onTrim.map { handler in { handler(job) } }
                )
            }
        }
        .padding(.bottom, 4)
    }
}
