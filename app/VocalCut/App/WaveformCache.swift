import AVFoundation
import Foundation

// MARK: - Real peak waveform
//
// Decodes a local audio file once at 8 kHz mono and keeps the loudest sample per
// bucket. Results are cached per path, so reopening a trim sheet or flipping
// between stems never hits the decoder twice.

@MainActor
enum WaveformCache {
    /// Bars per envelope. Both the trim sheet and the preview use the same count
    /// so a given file always gets the same silhouette.
    ///
    /// `nonisolated` so it can serve as a default argument, which the compiler
    /// evaluates outside the main actor.
    nonisolated static let bucketCount = 96

    private static var cache: [String: [CGFloat]] = [:]
    private static var running: [String: Task<[CGFloat]?, Never>] = [:]

    /// Quiet baseline drawn until the real peaks arrive.
    static func flat(buckets: Int = bucketCount) -> [CGFloat] {
        Array(repeating: 2.5, count: max(buckets, 1))
    }

    static func heights(for url: URL, buckets: Int = bucketCount) async -> [CGFloat]? {
        let key = "\(url.path)|\(buckets)|\(stamp(url))"
        if let cached = cache[key] { return cached }
        if let task = running[key] { return await task.value }

        let task = Task.detached(priority: .utility) {
            await extract(url: url, buckets: buckets)
        }
        running[key] = task
        let result = await task.value
        running[key] = nil
        if let result { cache[key] = result }
        return result
    }

    private static func stamp(_ url: URL) -> Int {
        let date = try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return Int(date?.timeIntervalSince1970 ?? 0)
    }

    /// Returns bar heights in points (6...56) scaled to the loudest bucket.
    nonisolated private static func extract(url: URL, buckets: Int) async -> [CGFloat]? {
        guard buckets > 1 else { return nil }

        let asset = AVURLAsset(url: url)
        guard let track = try? await asset.loadTracks(withMediaType: .audio).first else { return nil }
        guard let duration = try? await asset.load(.duration) else { return nil }

        let seconds = CMTimeGetSeconds(duration)
        guard seconds.isFinite, seconds > 0 else { return nil }
        guard let reader = try? AVAssetReader(asset: asset) else { return nil }

        let sampleRate = 8000.0
        let settings: [String: Any] = [
            AVFormatIDKey: kAudioFormatLinearPCM,
            AVSampleRateKey: sampleRate,
            AVNumberOfChannelsKey: 1,
            AVLinearPCMBitDepthKey: 32,
            AVLinearPCMIsFloatKey: true,
            AVLinearPCMIsBigEndianKey: false,
        ]

        let output = AVAssetReaderTrackOutput(track: track, outputSettings: settings)
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { return nil }
        reader.add(output)
        guard reader.startReading() else { return nil }

        let totalFrames = max(seconds * sampleRate, 1)
        var peaks = [Float](repeating: 0, count: buckets)
        var frames: Double = 0

        while reader.status == .reading, let sample = output.copyNextSampleBuffer() {
            guard let block = CMSampleBufferGetDataBuffer(sample) else { continue }
            var length = 0
            var pointer: UnsafeMutablePointer<Int8>?
            let status = CMBlockBufferGetDataPointer(
                block,
                atOffset: 0,
                lengthAtOffsetOut: nil,
                totalLengthOut: &length,
                dataPointerOut: &pointer
            )
            guard status == kCMBlockBufferNoErr, let pointer else { continue }

            let count = length / MemoryLayout<Float>.size
            let floats = UnsafeRawPointer(pointer).assumingMemoryBound(to: Float.self)
            for index in 0..<count {
                let bucket = min(buckets - 1, Int(frames / totalFrames * Double(buckets)))
                let value = abs(floats[index])
                if value > peaks[bucket] { peaks[bucket] = value }
                frames += 1
            }
        }

        guard reader.status == .completed else {
            reader.cancelReading()
            return nil
        }
        let loudest = peaks.max() ?? 0
        guard loudest > 0.0005 else { return nil }

        // Lift quiet passages a little; a plain linear scale hides the groove.
        return peaks.map { peak in
            let normalized = min(Double(peak / loudest), 1)
            return CGFloat(6 + pow(normalized, 0.7) * 50)
        }
    }
}
