import AppKit
import AVFoundation
import Foundation
import Observation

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

