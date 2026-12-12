import AVFoundation
import SwiftUI

// MARK: - Preview screen

struct PreviewView: View {
    let job: Job

    @Environment(AppModel.self) private var model
    @State private var player = PreviewPlayer()
    @State private var waveHeights: [CGFloat] = WaveformCache.flat()

    private var result: JobResult? { job.result }
    private var stems: [Stem: URL] { result?.stems ?? [:] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header
                compareCard
                mixCard
                foot
            }
            .padding(.horizontal, Theme.bodySidePadding)
            .padding(.vertical, Theme.bodyPadding)
        }
        .onAppear { player.load(job: job) }
        .onDisappear { player.stop() }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            Button {
                player.stop()
                model.backToResults()
            } label: {
                Image(systemName: "chevron.left")
            }
            .buttonStyle(RoundIconButtonStyle(tint: Theme.ink2))
            .help(L("preview.back"))

            VStack(alignment: .leading, spacing: 4) {
                Text(job.fileName)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text(metaLine)
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink2)
                    .lineLimit(1)
            }

            Spacer(minLength: 12)

            HStack(spacing: 6) {
                StatusDot(color: Theme.green)
                Text(L("preview.chip"))
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink2)
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(Theme.card)
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Theme.line, lineWidth: 1))
        }
    }

    private var metaLine: String {
        let duration = job.probe?.duration ?? player.duration
        let rate = job.probe.map { Format.rate($0.sampleRate) } ?? model.rateText
        let preset = result?.preset ?? model.settings.preset
        return L(
            "preview.meta",
            Format.duration(duration),
            rate,
            L(preset.titleKey),
            Int64(stems.count)
        )
    }

    // MARK: Compare card

    private var compareCard: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(spacing: 12) {
                Text(L("preview.listen"))
                    .font(Theme.eyebrow)
                    .tracking(0.9)
                    .textCase(.uppercase)
                    .foregroundStyle(Theme.ink3)

                SegmentedControl(
                    options: PreviewPlayer.Source.allCases.map { source in
                        SegmentedControl<PreviewPlayer.Source>.Option(
                            source,
                            L(source.titleKey),
                            isEnabled: player.has(source)
                        )
                    },
                    selection: Binding(
                        get: { player.active },
                        set: { player.select($0) }
                    )
                )

                abButton

                Spacer(minLength: 8)
            }

            WaveformStrip(
                heights: waveHeights,
                progress: player.progress,
                onSeek: { player.seek(fraction: $0) }
            )
            .task(id: player.currentURL) {
                guard let url = player.currentURL else {
                    waveHeights = WaveformCache.flat()
                    return
                }
                guard let peaks = await WaveformCache.heights(for: url) else { return }
                guard !Task.isCancelled, player.currentURL == url else { return }
                withAnimation(.easeOut(duration: 0.25)) { waveHeights = peaks }
            }

            transport
        }
        .padding(18)
        .cardSurface()
    }

    private var abButton: some View {
        Button {
            player.toggleCompare()
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(player.compareOriginal ? Theme.ink3 : Theme.accent)
                    .frame(width: 6, height: 6)
                Text(
                    player.compareOriginal
                        ? L("preview.sideA")
                        : L("preview.sideB", L(player.monitorTitleKey))
                )
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(player.compareOriginal ? Theme.ink2 : Theme.accentInk)
            }
            .padding(.horizontal, 10)
            .frame(height: 26)
            .background(player.compareOriginal ? Theme.softFill : Theme.accentSoft)
            .clipShape(Capsule())
            .overlay(
                Capsule().strokeBorder(
                    player.compareOriginal ? Theme.line : Theme.accentLine,
                    lineWidth: 1
                )
            )
        }
        .buttonStyle(.plain)
        .disabled(!player.has(.original))
        .help(L("preview.ab"))
    }

    private var transport: some View {
        HStack(spacing: 14) {
            Button {
                player.skip(-10)
            } label: {
                Image(systemName: "gobackward.10")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink2)
            }
            .buttonStyle(.plain)
            .disabled(!player.isReady)

            Button {
                player.togglePlay()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(Theme.accent)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!player.isReady)
            .help(player.isPlaying ? L("preview.pause") : L("preview.play"))

            Button {
                player.skip(10)
            } label: {
                Image(systemName: "goforward.10")
                    .font(.system(size: 15))
                    .foregroundStyle(Theme.ink2)
            }
            .buttonStyle(.plain)
            .disabled(!player.isReady)

            Text("\(Format.clock(player.currentTime)) / \(Format.clock(player.duration))")
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
                .monospacedDigit()

            Spacer(minLength: 12)

            Image(systemName: "speaker.wave.2")
                .font(.system(size: 12))
                .foregroundStyle(Theme.ink3)

            Slider(
                value: Binding(
                    get: { player.volume },
                    set: { player.volume = $0 }
                ),
                in: 0...1
            )
            .controlSize(.mini)
            .tint(Theme.ink2)
            .frame(width: 92)
        }
    }

    // MARK: Mix card

    private var stemRows: [(stem: Stem, source: PreviewPlayer.Source, url: URL)] {
        Stem.allCases.compactMap { stem in
            guard let source = previewSource(stem), let url = stems[stem] else { return nil }
            return (stem, source, url)
        }
    }

    private func previewSource(_ stem: Stem) -> PreviewPlayer.Source? {
        switch stem {
        case .vocals: return .vocals
        case .instrumental: return .instrumental
        default: return nil
        }
    }

    private var mixCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(L("preview.mix"))
                    .font(Theme.sectionTitle)
                    .foregroundStyle(Theme.ink)
                Text(L("preview.mixHint"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
                Spacer(minLength: 8)
                Button(L("preview.reset")) { player.resetMix() }
                    .buttonStyle(LinkButtonStyle())
                    .disabled(!player.hasCustomMix)
            }

            if stemRows.isEmpty {
                Text(L("preview.noAudio"))
                    .font(Theme.body)
                    .foregroundStyle(Theme.ink3)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(stemRows.enumerated()), id: \.offset) { index, row in
                        if index > 0 {
                            Rectangle()
                                .fill(Theme.line)
                                .frame(height: 1)
                                .padding(.leading, 18)
                        }
                        mixRow(stem: row.stem, source: row.source, url: row.url)
                    }
                }
            }
        }
        .padding(18)
        .cardSurface()
    }

    private func mixRow(stem: Stem, source: PreviewPlayer.Source, url: URL) -> some View {
        HStack(spacing: 10) {
            RoundedRectangle(cornerRadius: 2)
                .fill(stemColor(stem))
                .frame(width: 7, height: 7)

            Text(L(stem.titleKey))
                .font(Theme.rowName)
                .foregroundStyle(Theme.ink)
                .frame(width: 92, alignment: .leading)

            mixToggle("M", on: player.isMuted(source), tint: Theme.accent) {
                player.toggleMute(source)
            }
            .help(L("preview.mute"))

            mixToggle("S", on: player.isSolo(source), tint: Theme.ink) {
                player.toggleSolo(source)
            }
            .help(L("preview.solo"))

            Slider(
                value: Binding(
                    get: { player.level(for: source) },
                    set: { player.setLevel($0, for: source) }
                ),
                in: 0...1
            )
            .controlSize(.mini)
            .tint(stemColor(stem))
            .frame(minWidth: 80, maxWidth: 220)

            Text(dbLabel(player.level(for: source)))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink2)
                .monospacedDigit()
                .frame(width: 58, alignment: .trailing)

            Text(sizeLabel(for: url))
                .font(Theme.mono)
                .foregroundStyle(Theme.ink3)
                .monospacedDigit()
                .frame(width: 66, alignment: .trailing)

            Button {
                model.reveal(job)
            } label: {
                Image(systemName: "folder")
                    .font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(RoundIconButtonStyle())
            .help(L("titlebar.openOutput"))
        }
        .padding(.vertical, 7)
        .padding(.trailing, 2)
    }

    private func mixToggle(_ title: String, on: Bool, tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .bold, design: .rounded))
                .foregroundStyle(on ? Color.white : Theme.ink3)
                .frame(width: 22, height: 22)
                .background(on ? tint : Theme.softFill)
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .overlay(
                    RoundedRectangle(cornerRadius: 5)
                        .strokeBorder(on ? tint : Theme.line, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private func dbLabel(_ value: Double) -> String {
        guard value > 0.0001 else { return "−∞ dB" }
        let text = String(format: "%.1f dB", 20 * log10(value))
        return text.replacingOccurrences(of: "-", with: "−")
    }

    private func stemColor(_ stem: Stem) -> Color {
        switch stem {
        case .vocals: return Theme.accent
        case .drums: return Theme.ink2
        case .bass: return Theme.ink3
        case .other: return Theme.lineStrong
        case .instrumental: return Theme.green
        }
    }

    private func fileDetail(for url: URL) -> String {
        let format = (result?.format ?? model.settings.format).label
        if (result?.format ?? model.settings.format) == .aac {
            return "\(format) 256 kbps"
        }
        let depth = result?.depth ?? model.settings.depth
        return "\(format) \(depth)-bit"
    }

    private func sizeLabel(for url: URL) -> String { Format.fileSize(of: url) }

    // MARK: Foot

    private var foot: some View {
        HStack(spacing: 10) {
            Text(L("preview.footHint"))
                .font(Theme.meta)
                .foregroundStyle(Theme.ink3)
            Spacer(minLength: 12)
            Button(L("preview.back")) {
                player.stop()
                model.backToResults()
            }
            .buttonStyle(GhostButtonStyle())

            Button(L("done.openFolder")) {
                model.openOutputFolder()
            }
            .buttonStyle(PrimaryButtonStyle())
        }
        .padding(.top, 2)
    }
}

// MARK: - Waveform strip

struct WaveformStrip: View {
    let heights: [CGFloat]
    let progress: Double
    var onSeek: ((Double) -> Void)?

    var body: some View {
        GeometryReader { geo in
            let count = max(heights.count, 1)
            let spacing: CGFloat = 2
            let width = max(1, (geo.size.width - spacing * CGFloat(count - 1)) / CGFloat(count))
            let played = Int((min(max(progress, 0), 1) * Double(count)).rounded(.down))

            HStack(alignment: .center, spacing: spacing) {
                ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                    Capsule()
                        .fill(index < played ? Theme.accent.opacity(0.8) : Theme.ink3.opacity(0.35))
                        .frame(width: width, height: height)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .center)
            .contentShape(Rectangle())
            .gesture(
                SpatialTapGesture().onEnded { value in
                    guard geo.size.width > 0 else { return }
                    onSeek?(min(max(value.location.x / geo.size.width, 0), 1))
                }
            )
        }
        .frame(height: 76)
        .accessibilityHidden(true)
    }
}
