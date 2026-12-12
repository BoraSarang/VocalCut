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

    private func sizeLabel(for url: URL) -> String {
        let values = try? url.resourceValues(forKeys: [.fileSizeKey])
        guard let bytes = values?.fileSize else { return "–" }
        return ByteCountFormatter.string(fromByteCount: Int64(bytes), countStyle: .file)
    }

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

// MARK: - Preview audio

@Observable
final class PreviewPlayer {
    enum Source: String, CaseIterable, Identifiable {
        case original, vocals, instrumental

        var id: String { rawValue }
        var titleKey: String { "preview.\(rawValue)" }
    }

    private(set) var active: Source = .vocals
    private(set) var available: Set<Source> = []
    private(set) var isPlaying = false
    private(set) var currentTime: Double = 0
    private(set) var duration: Double = 0
    private(set) var compareOriginal = false
    private(set) var levels: [Source: Double] = [.vocals: 1, .instrumental: 1]
    private(set) var muted: Set<Source> = []
    private(set) var solo: Source?

    var volume: Double = 0.85 {
        didSet { applyVolumes() }
    }

    private var players: [Source: AVAudioPlayer] = [:]
    private var urls: [Source: URL] = [:]
    private var originalOffset: Double = 0
    private var ticker: Timer?
    private var fadeTimer: Timer?
    private var stemEnvelope: Double = 1
    private var originalEnvelope: Double = 0

    var isReady: Bool { players.isEmpty == false }
    var currentURL: URL? {
        if let stem = audibleStems().first, let url = urls[stem] { return url }
        return urls[.original] ?? urls[.vocals] ?? urls[.instrumental]
    }
    var progress: Double {
        guard duration > 0 else { return 0 }
        return min(max(currentTime / duration, 0), 1)
    }
    var monitorTitleKey: String {
        guard !compareOriginal else { return "preview.original" }
        let stems = audibleStems()
        if stems.count > 1 { return "preview.mixName" }
        return stems.first?.titleKey ?? "preview.vocals"
    }

    func has(_ source: Source) -> Bool { available.contains(source) }

    /// Loads up to three files: the source track, the vocal stem and the instrumental.
    func load(job: Job) {
        stop()
        players.removeAll()
        urls.removeAll()
        available = []

        var urls: [Source: URL] = [.original: job.url]
        if let stems = job.result?.stems {
            if let vocals = stems[.vocals] { urls[.vocals] = vocals }
            if let instrumental = stems[.instrumental] { urls[.instrumental] = instrumental }
        }
        self.urls = urls

        for source in Source.allCases {
            guard let url = urls[source],
                  let audio = try? AVAudioPlayer(contentsOf: url) else { continue }
            audio.prepareToPlay()
            players[source] = audio
            available.insert(source)
        }

        originalOffset = job.trimRange?.start ?? 0
        levels = [.vocals: 1, .instrumental: 1]
        muted = []
        solo = nil

        active = Source.allCases.first(where: { $0 != .original && players[$0] != nil })
            ?? Source.allCases.first(where: { players[$0] != nil })
            ?? .original
        compareOriginal = active == .original || players[.vocals] == nil
        // Default audition is the vocal stem, matching the old single-source preview.
        solo = defaultSolo

        duration = stemDuration ?? originalDuration
        currentTime = 0
        isPlaying = false
        stemEnvelope = compareOriginal ? 0 : 1
        originalEnvelope = compareOriginal ? 1 : 0
        seekAll(to: 0)
        applyVolumes()
    }

    // MARK: Transport

    func togglePlay() {
        guard isReady else { return }
        if isPlaying {
            pause()
            return
        }
        if currentTime >= duration - 0.02 {
            currentTime = 0
        }
        seekAll(to: currentTime)
        if compareOriginal, let original = players[.original] {
            original.play()
        } else {
            for stem in audibleStems() {
                players[stem]?.play()
            }
        }
        isPlaying = true
        startTicker()
    }

    func pause() {
        for audio in players.values { audio.pause() }
        isPlaying = false
        stopTicker()
        stopFade()
    }

    func skip(_ seconds: Double) {
        seek(to: currentTime + seconds)
    }

    func seek(fraction: Double) {
        seek(to: min(max(fraction, 0), 1) * duration)
    }

    func seek(to time: Double) {
        guard isReady else { return }
        let target = min(max(time, 0), max(duration - 0.02, 0))
        currentTime = target
        seekAll(to: target)
    }

    func select(_ source: Source) {
        guard players[source] != nil else { return }
        switch source {
        case .original:
            active = .original
            setMode(original: true)
        case .vocals:
            active = .vocals
            muted.remove(.vocals)
            solo = .vocals
            setMode(original: false)
        case .instrumental:
            active = .instrumental
            muted.remove(.instrumental)
            solo = .instrumental
            setMode(original: false)
        }
        applyVolumes()
    }

    func toggleCompare() {
        guard players[.original] != nil else { return }
        setMode(original: !compareOriginal)
    }

    func stop() {
        for audio in players.values {
            audio.pause()
            audio.currentTime = 0
        }
        stopTicker()
        stopFade()
        isPlaying = false
        currentTime = 0
    }

    // MARK: Stem mix

    func level(for stem: Source) -> Double { levels[stem] ?? 1 }

    func setLevel(_ value: Double, for stem: Source) {
        levels[stem] = min(max(value, 0), 1)
        ensureStemMonitor()
        applyVolumes()
    }

    func isMuted(_ stem: Source) -> Bool { muted.contains(stem) }
    func isSolo(_ stem: Source) -> Bool { solo == stem }

    func isAudible(_ stem: Source) -> Bool {
        guard players[stem] != nil else { return false }
        if let solo { return solo == stem && !muted.contains(stem) }
        return !muted.contains(stem)
    }

    func toggleMute(_ stem: Source) {
        if muted.contains(stem) {
            muted.remove(stem)
        } else {
            muted.insert(stem)
            if solo == stem { solo = nil }
            keepOneStemAudible(ignoring: stem)
        }
        ensureStemMonitor()
        syncStemPlayback()
    }

    func toggleSolo(_ stem: Source) {
        solo = solo == stem ? nil : stem
        if solo != nil { muted.remove(stem) }
        ensureStemMonitor()
        syncStemPlayback()
    }

    func resetMix() {
        levels = [.vocals: 1, .instrumental: 1]
        muted = []
        solo = defaultSolo
        ensureStemMonitor()
        syncStemPlayback()
    }

    var hasCustomMix: Bool {
        if !muted.isEmpty { return true }
        if solo != defaultSolo { return true }
        for stem in [Source.vocals, .instrumental] where abs((levels[stem] ?? 1) - 1) > 0.001 {
            return true
        }
        return false
    }

    private var defaultSolo: Source? {
        players[.vocals] != nil && players[.instrumental] != nil ? .vocals : nil
    }

    private func keepOneStemAudible(ignoring mutedStem: Source) {
        let stems = [Source.vocals, .instrumental].filter { players[$0] != nil }
        guard solo == nil,
              stems.allSatisfy({ muted.contains($0) }),
              let other = stems.first(where: { $0 != mutedStem }) else { return }
        muted.remove(other)
    }

    private func audibleStems() -> [Source] {
        let stems = [Source.vocals, .instrumental].filter { players[$0] != nil }
        if let solo, players[solo] != nil, !muted.contains(solo) { return [solo] }
        let open = stems.filter { !muted.contains($0) }
        return open.isEmpty ? stems : open
    }

    /// Keeps AVAudioPlayer instances in sync when mute/solo changes the audible set mid-playback.
    private func syncStemPlayback() {
        let audible = Set(audibleStems())
        let time = currentTime
        for stem in [Source.vocals, .instrumental] {
            guard let audio = players[stem] else { continue }
            if audible.contains(stem), isPlaying, !compareOriginal, !audio.isPlaying {
                audio.currentTime = min(time, max(audio.duration - 0.02, 0))
                audio.play()
            } else if !audible.contains(stem), audio.isPlaying {
                audio.pause()
            }
        }
        applyVolumes()
    }

    /// Any mix edit pulls playback over to the stem side so the change is audible.
    private func ensureStemMonitor() {
        guard compareOriginal, players[.vocals] != nil || players[.instrumental] != nil else { return }
        setMode(original: false)
    }

    // MARK: Switching

    private func setMode(original: Bool) {
        guard compareOriginal != original else {
            applyVolumes()
            return
        }
        let time = liveTime
        compareOriginal = original
        if isPlaying {
            // Start the incoming side at the live playhead, then crossfade both sides in place.
            if original {
                startOriginal(at: time)
            } else {
                startStems(at: time)
            }
            crossfade(original: original)
        } else {
            stemEnvelope = original ? 0 : 1
            originalEnvelope = original ? 1 : 0
            seekAll(to: time)
        }
        applyVolumes()
    }

    private func crossfade(original: Bool) {
        stopFade()
        let targetStem = original ? 0.0 : 1.0
        let targetOriginal = original ? 1.0 : 0.0
        let fromStem = stemEnvelope
        let fromOriginal = originalEnvelope
        let steps = 8
        var step = 0
        let timer = Timer(timeInterval: 0.016, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            step += 1
            let k = min(Double(step) / Double(steps), 1)
            let eased = 1 - pow(1 - k, 2)
            self.stemEnvelope = fromStem + (targetStem - fromStem) * eased
            self.originalEnvelope = fromOriginal + (targetOriginal - fromOriginal) * eased
            self.applyVolumes()
            guard k >= 1 else { return }
            timer.invalidate()
            self.fadeTimer = nil
            if original {
                for stem in [Source.vocals, .instrumental] { self.players[stem]?.pause() }
            } else {
                self.players[.original]?.pause()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        fadeTimer = timer
    }

    private func startOriginal(at time: Double) {
        guard let original = players[.original] else { return }
        original.currentTime = min(time + originalOffset, max(original.duration - 0.02, 0))
        original.volume = 0
        original.play()
    }

    private func startStems(at time: Double) {
        for stem in audibleStems() {
            guard let audio = players[stem] else { continue }
            audio.currentTime = min(time, max(audio.duration - 0.02, 0))
            audio.volume = 0
            audio.play()
        }
    }

    private func stopFade() {
        fadeTimer?.invalidate()
        fadeTimer = nil
    }

    // MARK: Clock

    private var clock: AVAudioPlayer? {
        if compareOriginal, let original = players[.original] { return original }
        if let stem = audibleStems().first, let audio = players[stem] { return audio }
        return players[.original]
    }

    private var liveTime: Double {
        guard let audio = clock else { return currentTime }
        if audio === players[.original] {
            return max(audio.currentTime - originalOffset, 0)
        }
        return audio.currentTime
    }

    private var stemDuration: Double? {
        players[.vocals]?.duration ?? players[.instrumental]?.duration
    }

    private var originalDuration: Double {
        guard let original = players[.original] else { return 0 }
        return max(original.duration - originalOffset, 0)
    }

    private func seekAll(to time: Double) {
        for stem in [Source.vocals, .instrumental] {
            players[stem]?.currentTime = min(time, max(players[stem]?.duration ?? 0 - 0.02, 0))
        }
        if let original = players[.original] {
            original.currentTime = min(time + originalOffset, max(original.duration - 0.02, 0))
        }
    }

    // MARK: Ticker

    private func startTicker() {
        stopTicker()
        let timer = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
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
        guard let audio = clock else { return }
        currentTime = audio === players[.original]
            ? max(audio.currentTime - originalOffset, 0)
            : audio.currentTime
        if isPlaying, !audio.isPlaying {
            isPlaying = false
            stopTicker()
            currentTime = 0
            seekAll(to: 0)
            applyVolumes()
        }
    }

    // MARK: Volume

    private func applyVolumes() {
        for (source, audio) in players {
            let gain: Double
            switch source {
            case .original:
                gain = originalEnvelope
            case .vocals, .instrumental:
                let stemGain = self.stemGain(source)
                gain = stemEnvelope * stemGain
            }
            audio.volume = Float(min(max(volume * gain, 0), 1))
        }
    }

    private func stemGain(_ stem: Source) -> Double {
        if let solo { return solo == stem && !muted.contains(stem) ? (levels[stem] ?? 1) : 0 }
        return muted.contains(stem) ? 0 : (levels[stem] ?? 1)
    }

    deinit {
        ticker?.invalidate()
        fadeTimer?.invalidate()
    }
}
