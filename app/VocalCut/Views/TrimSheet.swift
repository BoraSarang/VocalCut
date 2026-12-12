import AppKit
import AVFoundation
import SwiftUI

// MARK: - Range-loop player
//
// A small, sheet-scoped player. Unlike `PreviewPlayer` it knows a single loop
// region and rewinds to `loopStart` when the playhead reaches `loopEnd`.

@Observable
final class TrimPlayer {
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var isLoaded = false

    private var audio: AVAudioPlayer?
    private var ticker: Timer?
    private var loopStart: Double = 0
    private var loopEnd: Double = 0

    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }

    func load(url: URL) {
        stop()
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.prepareToPlay()
        player.volume = 0.9
        audio = player
        duration = player.duration
        isLoaded = true
        loopStart = 0
        loopEnd = player.duration
        currentTime = 0
    }

    func setLoop(start: Double, end: Double) {
        loopStart = max(0, min(start, duration))
        loopEnd = max(loopStart, min(end, duration))
        guard let audio, isPlaying else { return }
        if audio.currentTime < loopStart || audio.currentTime >= loopEnd {
            audio.currentTime = loopStart
            currentTime = loopStart
        }
    }

    func toggle() {
        isPlaying ? pause() : play()
    }

    func play() {
        guard let audio else { return }
        let start = min(max(loopStart, 0), max(loopEnd - 0.01, 0))
        if audio.currentTime < start || audio.currentTime >= loopEnd - 0.01 {
            audio.currentTime = start
        }
        audio.play()
        isPlaying = true
        startTicker()
    }

    func pause() {
        audio?.pause()
        isPlaying = false
        stopTicker()
    }

    func seek(_ time: Double) {
        guard let audio else { return }
        let target = min(max(time, 0), max(duration - 0.01, 0))
        audio.currentTime = target
        currentTime = target
    }

    func seek(fraction: Double) {
        seek(min(max(fraction, 0), 1) * duration)
    }

    func stop() {
        audio?.stop()
        audio = nil
        stopTicker()
        isPlaying = false
        currentTime = 0
    }

    // MARK: Ticker

    private func startTicker() {
        stopTicker()
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        ticker = timer
    }

    private func stopTicker() {
        ticker?.invalidate()
        ticker = nil
    }

    private func tick() {
        guard let audio else { return }
        if isPlaying {
            if audio.currentTime >= loopEnd - 0.02 || !audio.isPlaying {
                audio.currentTime = loopStart
                if !audio.isPlaying { audio.play() }
            }
        }
        currentTime = audio.currentTime
    }

    deinit {
        ticker?.invalidate()
    }
}

// MARK: - Trim sheet

struct TrimSheet: View {
    let job: Job

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    @State private var start: Double
    @State private var end: Double
    @State private var player = TrimPlayer()
    @State private var waveHeights: [CGFloat] = WaveformCache.flat()

    private let minLength = 0.25

    init(job: Job) {
        self.job = job
        let length = job.probe?.duration ?? 0
        _start = State(initialValue: job.trimRange?.start ?? 0)
        _end = State(initialValue: job.trimRange?.end ?? length)
    }

    private var duration: Double {
        player.duration > 0 ? player.duration : (job.probe?.duration ?? 0)
    }

    private var rangeLength: Double { max(0, end - start) }

    private var isWholeFile: Bool {
        duration > 0 && start <= 0.01 && end >= duration - 0.01
    }

    var body: some View {
        VStack(spacing: 0) {
            head
            Divider().overlay(Theme.line)
            bodyContent
            foot
        }
        .frame(width: 520)
        .background(Theme.window)
        .onAppear {
            model.beginTrim(job.id)
            prepare()
        }
        .onDisappear {
            player.stop()
            model.endTrim(job.id)
        }
        .onChange(of: start) { _, _ in syncLoop() }
        .onChange(of: end) { _, _ in syncLoop() }
    }

    // MARK: Head

    private var head: some View {
        HStack(alignment: .top, spacing: 16) {
            VStack(alignment: .leading, spacing: 4) {
                Text(L("trim.title"))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                Text(L("trim.sub"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
            }
            Spacer(minLength: 12)
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .bold))
            }
            .buttonStyle(RoundIconButtonStyle())
            .help(L("action.cancel"))
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    // MARK: Body

    private var bodyContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            trackRow
            waveformCard
            rangeRow
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
    }

    private var trackRow: some View {
        HStack(spacing: 12) {
            Button {
                player.toggle()
            } label: {
                Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 32, height: 32)
                    .background(Theme.accent)
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(!player.isLoaded)
            .help(player.isPlaying ? L("preview.pause") : L("preview.play"))

            VStack(alignment: .leading, spacing: 2) {
                Text(job.fileName)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Text("\(Format.position(player.currentTime)) / \(Format.position(rangeLength))")
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink3)
                    .monospacedDigit()
            }

            Spacer(minLength: 8)

            Button(L("trim.preview")) {
                if player.isPlaying {
                    player.pause()
                } else {
                    player.play()
                }
            }
            .buttonStyle(GhostButtonStyle(tiny: true))
            .disabled(!player.isLoaded)
        }
    }

    private var waveformCard: some View {
        VStack(spacing: 8) {
            TrimWaveform(
                heights: waveHeights,
                duration: max(duration, 0.01),
                playhead: player.progress,
                start: $start,
                end: $end,
                minLength: minLength,
                onScrub: { fraction in player.seek(fraction: fraction) }
            )
            .task(id: job.url) {
                guard let peaks = await WaveformCache.heights(for: job.url) else { return }
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) { waveHeights = peaks }
            }

            HStack {
                Text(L("trim.hint"))
                    .font(Theme.meta)
                    .foregroundStyle(Theme.ink3)
                Spacer(minLength: 8)
                Text("\(Format.position(player.currentTime)) / \(Format.position(duration))")
                    .font(Theme.mono)
                    .foregroundStyle(Theme.ink2)
                    .monospacedDigit()
            }
        }
        .padding(12)
        .background(Theme.card)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Theme.line, lineWidth: 1)
        )
    }

    private var rangeRow: some View {
        HStack(spacing: 8) {
            stat(L("trim.start"), value: Format.position(start), tint: Theme.ink)
            stat(L("trim.end"), value: Format.position(end), tint: Theme.ink)
            stat(L("trim.length"), value: Format.position(rangeLength), tint: Theme.accentInk)
        }
    }

    private func stat(_ title: String, value: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(Theme.eyebrow)
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(Theme.ink3)
            Text(value)
                .font(.system(size: 16, weight: .semibold, design: .monospaced))
                .foregroundStyle(tint)
                .monospacedDigit()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(Theme.softFill)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: Foot

    private var foot: some View {
        HStack(spacing: 10) {
            Button(L("trim.reset")) {
                start = 0
                end = duration
                player.seek(0)
            }
            .buttonStyle(GhostButtonStyle())
            .disabled(isWholeFile || duration <= 0)

            Spacer(minLength: 12)

            Button(L("action.cancel")) {
                dismiss()
            }
            .buttonStyle(GhostButtonStyle())
            .keyboardShortcut(.cancelAction)

            Button(L("trim.apply")) {
                apply()
            }
            .buttonStyle(PrimaryButtonStyle())
            .keyboardShortcut(.defaultAction)
            .disabled(duration <= 0 || rangeLength < minLength)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
        .hairlineTop()
    }

    // MARK: Actions

    private func prepare() {
        player.load(url: job.url)
        guard player.duration > 0 else { return }
        if job.trimRange == nil, duration > 0 {
            end = player.duration
        }
        start = min(max(start, 0), max(player.duration - minLength, 0))
        end = min(max(end, start + minLength), player.duration)
        player.setLoop(start: start, end: end)
    }

    private func syncLoop() {
        player.setLoop(start: start, end: end)
    }

    private func apply() {
        let range = isWholeFile ? nil : TrimRange(start: start, end: end)
        model.setTrim(job.id, range: range)
        dismiss()
    }
}

// MARK: - Dual-handle waveform

private struct TrimWaveform: View {
    let heights: [CGFloat]
    let duration: Double
    let playhead: Double
    @Binding var start: Double
    @Binding var end: Double
    let minLength: Double
    var onScrub: (Double) -> Void

    @State private var dragHandle: Handle?
    @State private var dragOrigin: Double = 0

    private enum Handle: Equatable {
        case start, end
    }

    /// Visible waveform height; the 92pt track leaves room for the knobs.
    private let bodyHeight: CGFloat = 84

    /// Grab area that sticks out on the outside of each handle. The inner side
    /// shares the gap between the handles, so a narrow selection still gives
    /// each end its own non-overlapping target.
    private let grabWidth: CGFloat = 22

    var body: some View {
        GeometryReader { geo in
            let width = max(geo.size.width, 1)
            let count = max(heights.count, 1)
            let spacing: CGFloat = 2
            let barWidth = max(1, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
            let startX = width * CGFloat(start / max(duration, 0.001))
            let endX = width * CGFloat(end / max(duration, 0.001))

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Theme.softFill)

                HStack(alignment: .center, spacing: spacing) {
                    ForEach(Array(heights.enumerated()), id: \.offset) { index, height in
                        Capsule()
                            .fill(barColor(index: index, count: count))
                            .frame(width: barWidth, height: height)
                    }
                }
                .frame(width: width, height: bodyHeight)
                .padding(.vertical, 4)
                .allowsHitTesting(false)

                Rectangle()
                    .fill(Theme.accent.opacity(0.07))
                    .frame(width: max(0, endX - startX), height: bodyHeight)
                    .offset(x: startX, y: 4)
                    .allowsHitTesting(false)

                Rectangle()
                    .fill(Theme.ink.opacity(0.28))
                    .frame(width: 1, height: bodyHeight - 8)
                    .offset(x: min(max(width * CGFloat(playhead), 0), max(width - 1, 0)), y: 8)
                    .allowsHitTesting(false)

                // Click or drag anywhere that is not a handle to move the playhead.
                Rectangle()
                    .fill(Color.clear)
                    .contentShape(Rectangle())
                    .frame(width: width, height: 92)
                    .gesture(scrubGesture(width: width))

                handleKnob(.start, x: startX, active: dragHandle == .start)
                handleKnob(.end, x: endX, active: dragHandle == .end)

                grabZone(.start, startX: startX, endX: endX, width: width)
                grabZone(.end, startX: startX, endX: endX, width: width)
            }
        }
        .frame(height: 92)
        .accessibilityHidden(true)
    }

    private func barColor(index: Int, count: Int) -> Color {
        let position = (Double(index) + 0.5) / Double(max(count, 1)) * duration
        let inside = position >= start && position <= end
        return inside ? Theme.accent.opacity(0.78) : Theme.ink3.opacity(0.28)
    }

    // MARK: Handles

    private func handleKnob(_ handle: Handle, x: CGFloat, active: Bool) -> some View {
        let isStart = handle == .start
        return ZStack {
            Capsule()
                .fill(Theme.accent)
                .frame(width: 2, height: bodyHeight - 6)

            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(Theme.card)
                .frame(width: active ? 13 : 11, height: active ? 28 : 24)
                .overlay(
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .strokeBorder(Theme.accent, lineWidth: 1.5)
                )
                .overlay(
                    Image(systemName: isStart ? "chevron.left" : "chevron.right")
                        .font(.system(size: 6.5, weight: .bold))
                        .foregroundStyle(Theme.accentInk)
                )
                .shadow(color: Theme.ink.opacity(0.12), radius: 2, y: 1)
        }
        .frame(width: 16, height: 92)
        .offset(x: x - 8)
        .allowsHitTesting(false)
        .animation(.easeOut(duration: 0.12), value: active)
    }

    private func grabZone(_ handle: Handle, startX: CGFloat, endX: CGFloat, width: CGFloat) -> some View {
        let gap = max(endX - startX, 0)
        let inner = min(grabWidth, gap / 2)
        let left = handle == .start ? max(0, startX - grabWidth) : max(0, endX - inner)
        let right = handle == .start ? min(width, startX + inner) : min(width, endX + grabWidth)
        let zoneWidth = max(right - left, 1)

        return Rectangle()
            .fill(Color.clear)
            .contentShape(Rectangle())
            .frame(width: zoneWidth, height: 92)
            .offset(x: left)
            .highPriorityGesture(handleDrag(handle, width: width))
            .onHover { inside in
                if inside { NSCursor.resizeLeftRight.set() } else { NSCursor.arrow.set() }
            }
    }

    // MARK: Gestures

    private func scrubGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                guard width > 0 else { return }
                onScrub(min(max(value.location.x / width, 0), 1))
            }
    }

    private func handleDrag(_ handle: Handle, width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { value in
                if dragHandle != handle {
                    dragHandle = handle
                    dragOrigin = handle == .start ? start : end
                }
                NSCursor.resizeLeftRight.set()

                let delta = Double(value.translation.width / max(width, 1)) * duration
                switch handle {
                case .start:
                    start = min(max(dragOrigin + delta, 0), max(end - minLength, 0))
                case .end:
                    end = min(max(dragOrigin + delta, start + minLength), duration)
                }
            }
            .onEnded { _ in
                dragHandle = nil
                NSCursor.arrow.set()
            }
    }
}
