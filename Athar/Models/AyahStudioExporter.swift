import SwiftUI
import AVFoundation
import UIKit

/// تصدير الاستوديو: صورةٌ للثابت، ومقطع MP4 للمتحرك. الرسمُ هو لوحة المعاينة نفسها،
/// فما يُرى في الشاشة هو ما يُحفظ.
@MainActor
enum AyahStudioExporter {
    enum Failure: Error { case render, writer, cancelled }

    /// عرض اللوحة بالنقاط عند التصدير؛ ومضروبًا في المقياس يعطي 1080 بكسل.
    private static let canvasWidth: CGFloat = 360
    static let fps: Int32 = 30

    private static func scale(_ design: StudioDesign) -> CGFloat { design.aspect.pixels.width / canvasWidth }

    private static func render(_ design: StudioDesign, _ text: StudioText, _ timeline: StudioTimeline,
                               photo: UIImage?, time: Double?, layers: AyahStudioCanvas.Layers,
                               opaque: Bool, credit: String? = nil) -> CGImage? {
        let canvas = AyahStudioCanvas(design: design, text: text, timeline: timeline, photo: photo,
                                      time: time, width: canvasWidth, layers: layers, credit: credit)
        let renderer = ImageRenderer(content: canvas)
        renderer.scale = scale(design)
        renderer.isOpaque = opaque
        return renderer.cgImage
    }

    // MARK: صورة

    static func image(design: StudioDesign, text: StudioText, photo: UIImage?) -> UIImage? {
        let timeline = StudioTimeline(text: text, motion: .still)
        guard let cg = render(design, text, timeline, photo: photo, time: nil, layers: .all, opaque: true)
        else { return nil }
        return UIImage(cgImage: cg)
    }

    // MARK: مقطع

    /// سطرُ القارئ تحت المرجع حين يحمل المقطعُ تلاوتَه.
    static func credit(_ voice: StudioVoiceTrack?) -> String? {
        voice.map { loc("تلاوة %1$@", $0.reciter.name) }
    }

    /// يكتب المقطع إطارًا إطارًا: الخلفية تُرسم مرّةً واحدة ثم تُقرَّب بالرسم، وطبقة
    /// النص لا يُعاد رسمها إلا حين تتبدّل شفافية كلمة — ففترات السكون بلا كلفة.
    /// ومع `voice` يُكتب مسارُ التلاوة (AAC) في الملف نفسه، وكل آيةٍ عند لحظة ظهورها.
    static func video(design: StudioDesign, text: StudioText, photo: UIImage?,
                      voice: StudioVoiceTrack? = nil,
                      progress: @escaping (Double) -> Void) async throws -> URL {
        // تلاوةٌ لا تطابق النص أو تطول على المقطع لا تُكتب — يُحفظ صامتًا بتوقيته المقدَّر.
        let voice = voice.flatMap { $0.durations.count == text.ayahCount && !$0.tooLong ? $0 : nil }
        let timeline = StudioTimeline(text: text, motion: design.motion, voice: voice?.durations)
        guard timeline.duration > 0 else { throw Failure.render }
        let credit = credit(voice)
        let size = design.aspect.pixels
        let width = Int(size.width), height = Int(size.height)

        guard let backdrop = render(design, text, timeline, photo: photo, time: nil,
                                    layers: .backdrop, opaque: true) else { throw Failure.render }

        // مقاطع المرّات السابقة تُزال أولًا — لا تتراكم في المجلد المؤقت.
        let temp = FileManager.default.temporaryDirectory
        for old in (try? FileManager.default.contentsOfDirectory(at: temp, includingPropertiesForKeys: nil)) ?? []
        where old.lastPathComponent.hasPrefix("athar-ayah-") && old.pathExtension == "mp4" {
            try? FileManager.default.removeItem(at: old)
        }
        let url = temp.appendingPathComponent("athar-ayah-\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 4_000_000,
                AVVideoMaxKeyFrameIntervalKey: 60,
            ],
        ])
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
        ])
        guard writer.canAdd(input) else { throw Failure.writer }
        writer.add(input)

        // التلاوة: التركيبةُ التي سُمعت في المعاينة تُقرأ عيّناتٍ خامًا وتُكتب AAC.
        var audioReader: AVAssetReader?
        var audioOutput: AVAssetReaderAudioMixOutput?
        var audioInput: AVAssetWriterInput?
        if let voice {
            let composition = try await voice.composition(starts: timeline.ayahStarts)
            let reader = try AVAssetReader(asset: composition)
            let output = AVAssetReaderAudioMixOutput(audioTracks: composition.tracks(withMediaType: .audio), audioSettings: [
                AVFormatIDKey: kAudioFormatLinearPCM,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVLinearPCMBitDepthKey: 16,
                AVLinearPCMIsFloatKey: false,
                AVLinearPCMIsBigEndianKey: false,
                AVLinearPCMIsNonInterleaved: false,
            ])
            let sound = AVAssetWriterInput(mediaType: .audio, outputSettings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 2,
                AVEncoderBitRateKey: 128_000,
            ])
            sound.expectsMediaDataInRealTime = false
            guard reader.canAdd(output), writer.canAdd(sound) else { throw Failure.writer }
            reader.add(output)
            writer.add(sound)
            guard reader.startReading() else { throw reader.error ?? Failure.writer }
            audioReader = reader
            audioOutput = output
            audioInput = sound
        }

        guard writer.startWriting() else { throw writer.error ?? Failure.writer }
        writer.startSession(atSourceTime: .zero)

        /// آخرُ ما كُتب من الصوت بالثواني، وهل انتهى.
        var audioClock = 0.0
        var audioDone = audioInput == nil
        var audioFailed = false
        /// يكتب من الصوت ما يسبق `limit`: الكاتبُ يشبك المسارين، فإن تأخّر أحدهما أوقف الآخر.
        func pumpAudio(until limit: Double) {
            guard !audioDone, let audioInput, let audioOutput else { return }
            while audioClock < limit, audioInput.isReadyForMoreMediaData {
                guard let sample = audioOutput.copyNextSampleBuffer() else {
                    audioInput.markAsFinished()
                    audioDone = true
                    if audioReader?.status == .failed { audioFailed = true }
                    return
                }
                let end = CMSampleBufferGetPresentationTimeStamp(sample) + CMSampleBufferGetDuration(sample)
                if end.seconds.isFinite { audioClock = end.seconds }
                guard audioInput.append(sample) else {
                    audioDone = true
                    audioFailed = true
                    return
                }
            }
        }

        let frames = max(1, Int((timeline.duration * Double(fps)).rounded()))
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        let bitmapInfo = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        let full = CGRect(x: 0, y: 0, width: width, height: height)
        var textImage: CGImage?
        var textKey: [UInt8] = []

        func abort(_ error: Error) -> Error {
            audioReader?.cancelReading()
            writer.cancelWriting()
            try? FileManager.default.removeItem(at: url)
            return error
        }

        for frame in 0..<frames {
            if Task.isCancelled { throw abort(Failure.cancelled) }
            let time = Double(frame) / Double(fps)

            // طبقة النص: مفتاحُها شفافيةُ كل كلمة مقرَّبةً — إن لم يتبدّل فالصورة هي هي.
            let key = text.words.indices.map { UInt8((timeline.opacity(word: $0, at: time) * 100).rounded()) }
            if key != textKey || textImage == nil {
                textImage = render(design, text, timeline, photo: nil, time: time, layers: .text,
                                   opaque: false, credit: credit)
                textKey = key
            }
            guard let textImage else { throw abort(Failure.render) }

            var waited = 0
            while !input.isReadyForMoreMediaData {
                pumpAudio(until: time + 1)
                if writer.status == .failed || audioFailed || waited > 4000 { throw abort(writer.error ?? Failure.writer) }
                // الإلغاء أثناء الانتظار يمرّ بالتنظيف نفسه: لا ملفَّ ناقصًا يبقى ولا رسالة خطأ.
                do { try await Task.sleep(nanoseconds: 2_000_000) } catch { throw abort(Failure.cancelled) }
                waited += 1
            }
            guard let pool = adaptor.pixelBufferPool else { throw abort(Failure.writer) }
            var maybeBuffer: CVPixelBuffer?
            CVPixelBufferPoolCreatePixelBuffer(nil, pool, &maybeBuffer)
            guard let buffer = maybeBuffer else { throw abort(Failure.writer) }

            CVPixelBufferLockBaseAddress(buffer, [])
            if let context = CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: width, height: height,
                                       bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                       space: colorSpace, bitmapInfo: bitmapInfo) {
                context.interpolationQuality = .high
                let zoom = CGFloat(timeline.zoom(at: time))
                let zoomed = CGRect(x: -(zoom - 1) * size.width / 2, y: -(zoom - 1) * size.height / 2,
                                    width: size.width * zoom, height: size.height * zoom)
                context.draw(backdrop, in: zoomed)
                context.draw(textImage, in: full)
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])

            guard adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: fps))
            else { throw abort(writer.error ?? Failure.writer) }
            pumpAudio(until: time + 1)
            if audioFailed { throw abort(writer.error ?? Failure.writer) }

            // بعد كل إطار: الرسم على الخيط الرئيس، فيُفسَح للواجهة (وزرّ الإلغاء) بين إطارٍ وآخر.
            progress(Double(frame + 1) / Double(frames))
            await Task.yield()
        }

        input.markAsFinished()
        // ما بقي من الصوت بعد آخر إطار.
        var drained = 0
        while !audioDone {
            pumpAudio(until: .infinity)
            if audioDone { break }
            if writer.status == .failed || drained > 4000 { throw abort(writer.error ?? Failure.writer) }
            do { try await Task.sleep(nanoseconds: 2_000_000) } catch { throw abort(Failure.cancelled) }
            drained += 1
        }
        if audioFailed { throw abort(writer.error ?? Failure.writer) }
        await writer.finishWriting()
        guard writer.status == .completed else { throw abort(writer.error ?? Failure.writer) }
        progress(1)
        return url
    }
}
