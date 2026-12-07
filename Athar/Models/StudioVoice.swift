import Foundation
import AVFoundation
import UIKit

// MARK: - تلاوة مقطع الاستوديو
//
// ملفّ كل آيةٍ من everyayah (المصدر نفسه الذي يتلو منه القارئ في المصحف) يُنزَّل إلى
// الذاكرة المؤقتة حين يختار صاحبُ المقطع حركةً وقارئًا، وتُرصّ الملفات في تركيبةٍ واحدة
// تبدأ كل آيةٍ فيها عند لحظتها في الخطّ الزمني. التركيبةُ نفسها تُسمع في المعاينة وتُكتب
// في المقطع — فما يُسمع هو ما يُحفظ.

/// تلاوةٌ جاهزة لمقطعٍ بعينه: ملفّ كل آيةٍ ومدّته.
struct StudioVoiceTrack: Equatable {
    let passage: StudioPassage
    let reciter: AyahReciter
    /// ملفّ كل آية على الجهاز.
    let files: [URL]
    /// مدّة كل ملفّ بالثواني.
    let durations: [Double]

    var total: Double { durations.reduce(0, +) }
    /// أطول مما يحمله مقطع: يُحفظ صامتًا ويُدَلّ صاحبُه على آياتٍ أقل.
    var tooLong: Bool { total > StudioTimeline.maxVoiceDuration }

    /// التركيبة: مسارٌ صوتيّ واحد، كل آيةٍ فيه عند لحظتها (`starts` من الخطّ الزمني).
    func composition(starts: [Double]) async throws -> AVMutableComposition {
        guard starts.count == files.count, !files.isEmpty else { throw StudioVoiceError.mismatch }
        let composition = AVMutableComposition()
        guard let lane = composition.addMutableTrack(withMediaType: .audio,
                                                     preferredTrackID: kCMPersistentTrackID_Invalid)
        else { throw StudioVoiceError.unreadable }
        let scale: CMTimeScale = 44_100
        for (k, file) in files.enumerated() {
            let asset = AVURLAsset(url: file, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
            guard let source = try await asset.loadTracks(withMediaType: .audio).first
            else { throw StudioVoiceError.unreadable }
            let range = try await source.load(.timeRange)
            let at = CMTime(seconds: starts[k], preferredTimescale: scale)
            // لا تتجاوز الآيةُ بدءَ التي تليها: الإدراجُ قبل نهاية المسار يشقّه ويزيح ما بعده.
            var length = range.duration
            if k + 1 < starts.count {
                let room = CMTime(seconds: starts[k + 1], preferredTimescale: scale) - at
                if room < length { length = room }
            }
            guard length > .zero else { continue }
            try lane.insertTimeRange(CMTimeRange(start: range.start, duration: length), of: source, at: at)
        }
        return composition
    }
}

enum StudioVoiceError: Error { case mismatch, unreadable, download }

// MARK: - الجلب والحفظ المؤقت

enum StudioVoiceLoader {
    /// مجلّد الذاكرة المؤقتة: النظام يُخليه إن ضاق، ونحن نقلّمه عند حدّه.
    static var directory: URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("StudioVoice", isDirectory: true)
    }
    static let cacheLimit = 80 * 1024 * 1024

    static func fileName(_ ref: AyahRef) -> String { String(format: "%03d%03d.mp3", ref.surah, ref.ayah) }

    static func local(_ ref: AyahRef, reciter: AyahReciter) -> URL {
        directory.appendingPathComponent(reciter.id, isDirectory: true).appendingPathComponent(fileName(ref))
    }

    static func remote(_ ref: AyahRef, reciter: AyahReciter) -> URL? {
        URL(string: reciter.url + fileName(ref))
    }

    /// مدّة ملفٍّ صوتيّ بدقّة (تقدير MP3 السريع يخطئ بأجزاء من الثانية تتراكم على الآيات).
    static func duration(of file: URL) async throws -> Double {
        let asset = AVURLAsset(url: file, options: [AVURLAssetPreferPreciseDurationAndTimingKey: true])
        guard let track = try await asset.loadTracks(withMediaType: .audio).first
        else { throw StudioVoiceError.unreadable }
        let seconds = try await track.load(.timeRange).duration.seconds
        guard seconds.isFinite, seconds > 0.05 else { throw StudioVoiceError.unreadable }
        return seconds
    }

    /// ملفّ الآية على الجهاز: الموجودُ يُعاد كما هو، والغائب يُنزَّل.
    static func file(for ref: AyahRef, reciter: AyahReciter, session: URLSession = .shared) async throws -> URL {
        let destination = local(ref, reciter: reciter)
        let fm = FileManager.default
        if let size = (try? fm.attributesOfItem(atPath: destination.path))?[.size] as? Int, size > 512 {
            return destination
        }
        guard let url = remote(ref, reciter: reciter) else { throw StudioVoiceError.download }
        var request = URLRequest(url: url)
        request.timeoutInterval = 25
        let (temp, response) = try await session.download(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            try? fm.removeItem(at: temp)
            throw StudioVoiceError.download
        }
        try fm.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? fm.removeItem(at: destination)
        try fm.moveItem(at: temp, to: destination)
        return destination
    }

    /// ملفّ الآية ومدّته. الملفّ المعطوب (تنزيلٌ انقطع) يُزال ليُجلب من جديد في المرّة القادمة.
    private static func fetched(_ ref: AyahRef, reciter: AyahReciter, index: Int) async throws -> (Int, URL, Double) {
        let url = try await file(for: ref, reciter: reciter)
        do {
            return (index, url, try await duration(of: url))
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }

    /// تلاوةُ المقطع كاملةً: آياتُه تُجلب أربعًا أربعًا، ثم تُقاس مددُها.
    static func track(for passage: StudioPassage, reciter: AyahReciter) async throws -> StudioVoiceTrack {
        trim()
        let refs = passage.refs
        var files = [URL?](repeating: nil, count: refs.count)
        var durations = [Double](repeating: 0, count: refs.count)
        try await withThrowingTaskGroup(of: (Int, URL, Double).self) { group in
            var next = 0
            while next < min(4, refs.count) {
                let index = next
                group.addTask { try await fetched(refs[index], reciter: reciter, index: index) }
                next += 1
            }
            while let (index, url, seconds) = try await group.next() {
                files[index] = url
                durations[index] = seconds
                if next < refs.count {
                    let index = next
                    group.addTask { try await fetched(refs[index], reciter: reciter, index: index) }
                    next += 1
                }
            }
        }
        let ready = files.compactMap { $0 }
        guard ready.count == refs.count else { throw StudioVoiceError.download }
        return StudioVoiceTrack(passage: passage, reciter: reciter, files: ready, durations: durations)
    }

    /// يُبقي المجلّد دون حدّه: الأقدمُ استعمالًا يُزال أولًا.
    static func trim(limit: Int = cacheLimit) {
        let fm = FileManager.default
        let keys: [URLResourceKey] = [.fileSizeKey, .contentModificationDateKey, .isRegularFileKey]
        guard let walker = fm.enumerator(at: directory, includingPropertiesForKeys: keys) else { return }
        var entries: [(url: URL, size: Int, date: Date)] = []
        for case let url as URL in walker {
            guard let v = try? url.resourceValues(forKeys: Set(keys)), v.isRegularFile == true else { continue }
            entries.append((url, v.fileSize ?? 0, v.contentModificationDate ?? .distantPast))
        }
        var total = entries.reduce(0) { $0 + $1.size }
        guard total > limit else { return }
        for entry in entries.sorted(by: { $0.date < $1.date }) {
            try? fm.removeItem(at: entry.url)
            total -= entry.size
            if total <= limit { break }
        }
    }
}

// MARK: - حالُ التلاوة في الشاشة

/// يجلب تلاوة المقطع، ويُسمعها في المعاينة دورةً بعد دورة مع الحركة.
@MainActor
final class StudioVoice: ObservableObject {
    enum State: Equatable { case off, loading, ready, failed }

    @Published private(set) var state: State = .off
    @Published private(set) var track: StudioVoiceTrack?
    /// لحظةُ بدء دورة المعاينة المسموعة — ساعةُ الحركة ما دام الصوت جاريًا. و`nil` والمعاينة صامتة.
    @Published private(set) var clockStart: Date?

    private var player: AVPlayer?
    private var loadTask: Task<Void, Never>?
    private var loopTask: Task<Void, Never>?
    private var observers: [NSObjectProtocol] = []
    /// نحن مَن أعلن بدء الصوت الآن — فلا نُسكت أنفسنا بإعلاننا.
    private var announcing = false
    private var ownsSession = false

    init() {
        let center = NotificationCenter.default
        // صوتٌ آخر في التطبيق بدأ (تلاوة، إذاعة، أذان): المعاينة تسكت له.
        observers.append(center.addObserver(forName: .atharAudioStarted, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { if let self, !self.announcing { self.silence() } }
        })
        // مكالمةٌ أو سيري: تسكت، ولا تعود إلا بيد صاحبها.
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] note in
            guard let raw = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
                  AVAudioSession.InterruptionType(rawValue: raw) == .began else { return }
            MainActor.assumeIsolated { self?.silence() }
        })
        // المعاينة تجربةٌ على الشاشة لا تلاوةٌ تُسمع خلفها.
        observers.append(center.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.silence() }
        })
    }

    deinit { observers.forEach(NotificationCenter.default.removeObserver) }

    /// التلاوة الجاهزة لهذا المقطع بعينه، إن وسعها مقطع.
    func usable(for passage: StudioPassage) -> StudioVoiceTrack? {
        guard state == .ready, let track, track.passage == passage, !track.tooLong else { return nil }
        return track
    }

    /// يجلب تلاوة المقطع بصوت هذا القارئ. الجاهزُ نفسه لا يُجلب مرّتين.
    func load(passage: StudioPassage, reciter: AyahReciter) {
        if let track, track.passage == passage, track.reciter == reciter, state == .ready { return }
        loadTask?.cancel()
        silence()
        track = nil
        state = .loading
        loadTask = Task { [weak self] in
            do {
                let track = try await StudioVoiceLoader.track(for: passage, reciter: reciter)
                guard !Task.isCancelled, let self else { return }
                self.track = track
                self.state = .ready
            } catch {
                guard !Task.isCancelled, let self else { return }
                self.track = nil
                self.state = .failed
            }
        }
    }

    /// بلا تلاوة.
    func turnOff() {
        loadTask?.cancel()
        loadTask = nil
        silence()
        track = nil
        state = .off
    }

    /// يُسمع التلاوة مع المعاينة: كل دورةٍ طولها `loop`، والصوتُ يبدأ معها من أوله.
    func play(starts: [Double], loop: Double) {
        silence()
        guard state == .ready, let track, !track.tooLong, loop > 0 else { return }
        loopTask = Task { [weak self] in
            guard let composition = try? await track.composition(starts: starts),
                  !Task.isCancelled, let self else { return }
            // لا يتداخل صوتان: ما كان يُتلى أو يُذاع يقف للمعاينة.
            Recitation.shared.pause()
            AyahAudio.shared.stop()
            RadioPlayer.shared.pause()
            self.announcing = true
            NotificationCenter.default.post(name: .atharAudioStarted, object: nil)
            self.announcing = false
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .default)
            try? session.setActive(true)
            self.ownsSession = true
            let player = AVPlayer(playerItem: AVPlayerItem(asset: composition))
            self.player = player
            while !Task.isCancelled {
                await player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero)
                if Task.isCancelled { return }
                player.play()
                self.clockStart = Date()
                try? await Task.sleep(nanoseconds: UInt64(loop * 1_000_000_000))
            }
        }
    }

    /// يُسكت المعاينة ويُبقي التلاوة جاهزةً للمقطع.
    func silence() {
        loopTask?.cancel()
        loopTask = nil
        player?.pause()
        player = nil
        if clockStart != nil { clockStart = nil }
        guard ownsSession else { return }
        ownsSession = false
        // الجلسة لا تُطفأ تحت صوتٍ آخر بدأ للتوّ.
        if !Recitation.shared.isPlaying, !AyahAudio.shared.isPlaying, !RadioPlayer.shared.isPlaying {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
