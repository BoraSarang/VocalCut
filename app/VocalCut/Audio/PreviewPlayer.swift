import AVFoundation
import Foundation
import Observation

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
