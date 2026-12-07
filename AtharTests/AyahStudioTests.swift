import XCTest
import AVFoundation
@testable import Athar

/// «استوديو الآيات»: المقاطع ومراجعها، والمختارات، ووحدات النص، والخطّ الزمني، والتصدير.
final class AyahStudioTests: XCTestCase {

    // MARK: المقطع

    func testPassageClampsToTheSurah() {
        let p = StudioPassage(surah: 112, from: 0, to: 99)
        XCTAssertEqual(p.from, 1)
        XCTAssertEqual(p.to, 4)
        let q = StudioPassage(surah: 2, from: 286, to: 3)
        XCTAssertEqual(q.from, 286)
        XCTAssertEqual(q.to, 286, "النهاية لا تسبق البداية")
    }

    func testReferenceWording() {
        XCTAssertEqual(StudioPassage(surah: 2, from: 255, to: 255).reference, "سورة البقرة · الآية 255")
        XCTAssertEqual(StudioPassage(surah: 2, from: 285, to: 286).reference, "سورة البقرة · الآيات 285 – 286")
        XCTAssertEqual(StudioPassage(surah: 112, from: 1, to: 4).reference, "سورة الإخلاص")
    }

    func testRefsAreConsecutive() {
        let p = StudioPassage(surah: 59, from: 22, to: 24)
        XCTAssertEqual(p.refs.map(\.ayah), [22, 23, 24])
        XCTAssertTrue(p.refs.allSatisfy { $0.surah == 59 })
    }

    // MARK: المختارات

    func testPresetsExistInTheMushafAndFit() {
        XCTAssertGreaterThanOrEqual(StudioPreset.all.count, 20)
        XCTAssertEqual(Set(StudioPreset.all.map(\.id)).count, StudioPreset.all.count, "معرّفات فريدة")
        for preset in StudioPreset.all {
            XCTAssertFalse(preset.title.isEmpty)
            for ref in preset.passage.refs {
                XCTAssertNotNil(Quran.text(ref), "\(preset.id): \(ref.surah):\(ref.ayah) غير موجودة")
            }
            XCTAssertGreaterThan(preset.passage.wordCount, 0, preset.id)
            XCTAssertTrue(preset.passage.fits, "\(preset.id) أطول من صورة واحدة")
        }
    }

    func testPresetBoundsWereNotClamped() {
        // لو كُتب رقم آيةٍ خارج السورة لقُصّ بصمت — يُتحقق من المواضع المشهورة بأعيانها.
        func passage(_ id: String) -> StudioPassage? { StudioPreset.all.first { $0.id == id }?.passage }
        XCTAssertEqual(passage("kursi"), StudioPassage(surah: 2, from: 255, to: 255))
        XCTAssertEqual(passage("baqarah-end")?.to, 286)
        XCTAssertEqual(passage("fatihah")?.to, 7)
        XCTAssertEqual(passage("hashr-end")?.to, 24)
        XCTAssertEqual(passage("duha")?.to, 11)
    }

    func testWholeLongSurahDoesNotFit() {
        XCTAssertFalse(StudioPassage(surah: 2, from: 1, to: 286).fits)
        XCTAssertTrue(StudioPassage(surah: 2, from: 255, to: 255).fits)
    }

    // MARK: النص

    func testNaskhTextKeepsTheMushafWordsAndAddsOnlyTheMarker() {
        let p = StudioPassage(surah: 112, from: 1, to: 4)
        let text = StudioText(passage: p, font: .naskh)
        // الكلمات هي كلمات المصحف المضمَّن نفسها بترتيبها، وآخر كلمة في كل آية معها علامة رأسها.
        var expected: [String] = []
        for ref in p.refs {
            var words = (Quran.text(ref) ?? "").split(separator: " ").map(String.init)
            XCTAssertFalse(words.isEmpty)
            let last = words.removeLast()
            expected.append(contentsOf: words)
            expected.append(last)
        }
        XCTAssertEqual(text.words.count, expected.count)
        for (i, range) in text.words.enumerated() {
            let word = String(text.string[range])
            if text.ayahEnds.contains(i) {
                XCTAssertTrue(word.hasPrefix(expected[i]), "كلمة رأس الآية تبدأ بكلمة المصحف")
                XCTAssertTrue(word.unicodeScalars.contains { $0.value == 0x06DD }, "علامة رأس الآية")
            } else {
                XCTAssertEqual(word, expected[i])
            }
        }
    }

    func testWordRangesTileTheStringInOrder() {
        for font in StudioFont.available {
            let text = StudioText(passage: StudioPassage(surah: 2, from: 285, to: 286), font: font)
            XCTAssertFalse(text.words.isEmpty)
            var cursor = text.string.startIndex
            for range in text.words {
                XCTAssertGreaterThanOrEqual(range.lowerBound, cursor)
                XCTAssertFalse(text.string[range].contains(" "))
                cursor = range.upperBound
            }
            XCTAssertEqual(cursor, text.string.endIndex)
            XCTAssertEqual(text.ayahEnds.count, 2)
            XCTAssertEqual(text.ayahEnds.last, text.words.count - 1)
            XCTAssertEqual(text.ayahEnds, text.ayahEnds.sorted())
        }
    }

    func testMushafFontTextComesFromTheMadinahBookUnchanged() throws {
        try XCTSkipUnless(MadinahMushaf.isAvailable, "مصحف المدينة غير محمَّل في هذا البناء")
        let p = StudioPassage(surah: 2, from: 255, to: 255)
        let text = StudioText(passage: p, font: .mushaf)
        let source = try XCTUnwrap(MadinahMushaf.book?.text(surah: 2, ayah: 255, withMarker: true))
        XCTAssertEqual(text.string.split(separator: " ").map(String.init),
                       source.split(separator: " ").map(String.init))
    }

    // MARK: الخطّ الزمني

    func testStillHasNoDuration() {
        let text = StudioText(passage: StudioPreset.all[0].passage, font: .naskh)
        let t = StudioTimeline(text: text, motion: .still)
        XCTAssertEqual(t.duration, 0)
        XCTAssertEqual(t.opacity(word: 0, at: 0), 1, "الصورة الثابتة كل كلماتها ظاهرة")
        XCTAssertEqual(t.zoom(at: 3), 1)
    }

    func testEveryWordIsFullyShownBeforeTheEnd() {
        let passages = StudioPreset.all.map(\.passage) + [StudioPassage(surah: 78, from: 1, to: 40)]
        for passage in passages {
            let text = StudioText(passage: passage, font: .naskh)
            for motion in StudioMotion.allCases where motion.isAnimated {
                let t = StudioTimeline(text: text, motion: motion)
                XCTAssertGreaterThan(t.duration, 0)
                XCTAssertLessThanOrEqual(t.duration, StudioTimeline.maxDuration + 0.001)
                XCTAssertEqual(t.starts, t.starts.sorted(), "الكلمات تظهر بترتيبها")
                XCTAssertEqual(t.opacity(word: 0, at: 0), 0, "يبدأ المقطع خاليًا")
                let last = text.words.count - 1
                XCTAssertEqual(t.opacity(word: last, at: t.duration), 1,
                               "\(passage.reference) \(motion.rawValue): آخر كلمة لم تكتمل")
                XCTAssertLessThanOrEqual(t.starts[last] + t.fade, t.duration - 1.0,
                                         "يبقى النص كاملًا لحظةً قبل النهاية")
            }
        }
    }

    func testOpacityIsBoundedAndMonotonic() {
        let text = StudioText(passage: StudioPassage(surah: 94, from: 1, to: 8), font: .naskh)
        let t = StudioTimeline(text: text, motion: .byWord)
        for i in text.words.indices {
            var previous = 0.0
            var time = 0.0
            while time <= t.duration {
                let o = t.opacity(word: i, at: time)
                XCTAssertGreaterThanOrEqual(o, 0)
                XCTAssertLessThanOrEqual(o, 1)
                XCTAssertGreaterThanOrEqual(o, previous - 1e-9)
                previous = o
                time += 0.05
            }
        }
    }

    func testByAyahRevealsAnAyahTogether() {
        let text = StudioText(passage: StudioPassage(surah: 112, from: 1, to: 4), font: .naskh)
        let t = StudioTimeline(text: text, motion: .byAyah)
        var first = 0
        var previousStart = -1.0
        for end in text.ayahEnds {
            let starts = Set(t.starts[first...end])
            XCTAssertEqual(starts.count, 1, "كلمات الآية تظهر معًا")
            XCTAssertGreaterThan(starts.first!, previousStart)
            previousStart = starts.first!
            first = end + 1
        }
    }

    func testZoomIsGentle() {
        let text = StudioText(passage: StudioPreset.all[0].passage, font: .naskh)
        let t = StudioTimeline(text: text, motion: .fade)
        XCTAssertEqual(t.zoom(at: 0), 1, accuracy: 0.0001)
        XCTAssertLessThanOrEqual(t.zoom(at: t.duration * 2), 1.08)
        XCTAssertGreaterThan(t.zoom(at: t.duration), 1.0)
    }

    // MARK: التصدير

    @MainActor
    func testImageExportHasTheChosenPixelSize() throws {
        for aspect in StudioAspect.allCases {
            var design = StudioDesign()
            design.aspect = aspect
            design.font = .naskh
            let text = StudioText(passage: design.passage, font: design.font)
            let image = try XCTUnwrap(AyahStudioExporter.image(design: design, text: text, photo: nil))
            let cg = try XCTUnwrap(image.cgImage)
            XCTAssertEqual(CGFloat(cg.width), aspect.pixels.width, accuracy: 2)
            XCTAssertEqual(CGFloat(cg.height), aspect.pixels.height, accuracy: 2)
        }
    }

    @MainActor
    func testEveryBackdropRendersInEveryAspect() throws {
        XCTAssertEqual(StudioBackdrop.allCases.filter { $0.scene != nil }.count, 3, "مآذن وكثبان وجبال")
        for backdrop in StudioBackdrop.allCases {
            XCTAssertFalse(backdrop.title.isEmpty)
            XCTAssertEqual(backdrop.colors.count, 3)
            for aspect in StudioAspect.allCases {
                var design = StudioDesign()
                design.backdrop = backdrop
                design.aspect = aspect
                design.font = .naskh
                if backdrop.isLight { design.ink = .ink }
                let text = StudioText(passage: design.passage, font: design.font)
                XCTAssertNotNil(AyahStudioExporter.image(design: design, text: text, photo: nil),
                                "\(backdrop.rawValue) \(aspect.rawValue)")
            }
        }
    }

    @MainActor
    func testVideoExportWritesAPlayableFile() async throws {
        var design = StudioDesign()
        design.passage = StudioPassage(surah: 108, from: 1, to: 3)
        design.motion = .fade
        design.aspect = .square
        design.font = .naskh
        let text = StudioText(passage: design.passage, font: design.font)
        var reported: [Double] = []
        let url = try await AyahStudioExporter.video(design: design, text: text, photo: nil) { reported.append($0) }
        defer { try? FileManager.default.removeItem(at: url) }

        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        let expected = StudioTimeline(text: text, motion: .fade).duration
        XCTAssertEqual(duration, expected, accuracy: 0.2)
        let tracks = try await asset.loadTracks(withMediaType: .video)
        let track = try XCTUnwrap(tracks.first)
        let size = try await track.load(.naturalSize)
        XCTAssertEqual(size.width, 1080, accuracy: 1)
        XCTAssertEqual(size.height, 1080, accuracy: 1)
        XCTAssertEqual(reported, reported.sorted(), "التقدّم لا يتراجع")
        XCTAssertEqual(reported.last ?? 0, 1, accuracy: 0.05)
    }
}
