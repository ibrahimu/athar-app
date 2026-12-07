import XCTest
import SwiftUI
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

    // MARK: المقروئية

    @MainActor
    func testEveryPresetIsReadableInEveryDesign() {
        for preset in StudioPreset.all {
            for font in StudioFont.allCases {
                let text = StudioText(passage: preset.passage, font: font)
                for aspect in StudioAspect.allCases {
                    for backdrop in StudioBackdrop.allCases {
                        var design = StudioDesign()
                        design.passage = preset.passage
                        design.font = font
                        design.aspect = aspect
                        design.backdrop = backdrop
                        XCTAssertTrue(AyahStudioCanvas.isReadable(text: text, design: design),
                                      "\(preset.id) \(font.rawValue) \(aspect.rawValue) \(backdrop.rawValue)")
                    }
                }
            }
        }
    }

    /// أطول ما يقبله الاستوديو يصغر خطُّه حتى يسعه صندوقه — لا يُقصّ ولا ينزل على المشهد —
    /// ومقاسُ القصة بلا مشهدٍ يحمله بحجمٍ يُقرأ.
    @MainActor
    func testTheLongestPassageShrinksInsteadOfOverflowing() throws {
        var to = 1
        while StudioPassage(surah: 18, from: 1, to: to + 1).fits { to += 1 }
        let passage = StudioPassage(surah: 18, from: 1, to: to)
        XCTAssertGreaterThan(passage.wordCount, 100)
        XCTAssertLessThanOrEqual(passage.wordCount, StudioPassage.maxWords)

        for font in StudioFont.allCases {
            let text = StudioText(passage: passage, font: font)
            for aspect in StudioAspect.allCases {
                for backdrop in [StudioBackdrop.night, .minarets, .dunes, .mountains] {
                    var design = StudioDesign()
                    design.passage = passage
                    design.font = font
                    design.aspect = aspect
                    design.backdrop = backdrop
                    let box = AyahStudioCanvas.textBox(design: design, width: 360)
                    let size = AyahStudioCanvas.fontSize(text: text.string, design: design, width: 360)
                    let height = try XCTUnwrap(AyahStudioCanvas.textHeight(text.string, font: font,
                                                                           size: size, width: box.width))
                    let label = "\(font.rawValue) \(aspect.rawValue) \(backdrop.rawValue)"
                    XCTAssertLessThanOrEqual(height, box.height, label)
                    XCTAssertEqual(AyahStudioCanvas.isReadable(text: text, design: design),
                                   size >= box.width * AyahStudioCanvas.readableShare, label)
                }
            }
            var story = StudioDesign()
            story.passage = passage
            story.font = font
            story.aspect = .story
            XCTAssertTrue(AyahStudioCanvas.isReadable(text: text, design: story), font.rawValue)
        }
    }

    /// المشهد يأخذ ثلث اللوحة، فصندوق النص معه أقصر — وبالصورة يعود كاملًا ولو بقيت الخلفية مشهدًا.
    @MainActor
    func testSceneryShortensTheTextBoxUnlessAPhotoCoversIt() {
        for aspect in StudioAspect.allCases {
            var plain = StudioDesign()
            plain.aspect = aspect
            plain.backdrop = .night
            var scene = plain
            scene.backdrop = .minarets
            var photo = scene
            photo.usesPhoto = true
            let plainBox = AyahStudioCanvas.textBox(design: plain, width: 360)
            XCTAssertLessThan(AyahStudioCanvas.textBox(design: scene, width: 360).height, plainBox.height)
            XCTAssertEqual(AyahStudioCanvas.textBox(design: photo, width: 360).height, plainBox.height, accuracy: 0.001)
        }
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

    // MARK: الآيات مفردةً

    func testAyahStringsAreCutFromTheSameTextUnchanged() {
        for font in StudioFont.available {
            let text = StudioText(passage: StudioPassage(surah: 94, from: 1, to: 8), font: font)
            XCTAssertEqual(text.ayahCount, 8)
            // الآيات مفردةً، موصولةً بمسافة، هي نصُّ المقطع نفسه حرفًا بحرف.
            XCTAssertEqual((0..<text.ayahCount).map(text.ayahString).joined(separator: " "), text.string)
            for k in 0..<text.ayahCount {
                let range = try? XCTUnwrap(text.wordRange(ofAyah: k))
                XCTAssertEqual(range?.upperBound, text.ayahEnds[k])
                XCTAssertTrue(range.map { $0.allSatisfy { text.ayah(ofWord: $0) == k } } ?? false)
            }
            XCTAssertNil(text.wordRange(ofAyah: 8))
            XCTAssertEqual(text.ayahString(8), "")
        }
    }

    // MARK: الحركات لا تتشابه

    func testAyahByAyahIsOfferedOnlyForSeveralAyahs() {
        XCTAssertFalse(StudioMotion.available(ayahCount: 1).contains(.byAyah),
                       "في آيةٍ واحدة هي «ظهور هادئ» نفسها باسمٍ آخر")
        XCTAssertEqual(StudioMotion.available(ayahCount: 1), [.still, .fade, .byWord])
        XCTAssertEqual(StudioMotion.available(ayahCount: 2), StudioMotion.allCases)
    }

    func testAyahByAyahShowsOneAyahAtATime() {
        let text = StudioText(passage: StudioPassage(surah: 112, from: 1, to: 4), font: .naskh)
        let solo = StudioTimeline(text: text, motion: .byAyah)
        let fade = StudioTimeline(text: text, motion: .fade)
        XCTAssertTrue(solo.solo)
        XCTAssertFalse(fade.solo)
        XCTAssertFalse(StudioTimeline(text: text, motion: .byWord).solo)

        // «ظهور هادئ»: الآيات كلها معًا. «آية آية»: لا تجتمع آيتان ظاهرتين تمامًا.
        var time = 0.0
        while time <= solo.duration {
            let shown = (0..<text.ayahCount).filter { solo.ayahOpacity($0, at: time) > 0.99 }
            XCTAssertLessThanOrEqual(shown.count, 1, "عند \(time)")
            let total = (0..<text.ayahCount).reduce(0.0) { $0 + solo.ayahOpacity($1, at: time) }
            XCTAssertLessThanOrEqual(total, 1.0001, "آيتان تتزاحمان عند \(time)")
            time += 0.05
        }
        let middle = fade.duration / 2
        XCTAssertEqual((0..<text.ayahCount).filter { fade.ayahOpacity($0, at: middle) == 1 }.count, text.ayahCount)

        // كل آيةٍ تُرى كاملةً في نوبتها، وآخرها تبقى إلى النهاية.
        for k in 0..<text.ayahCount {
            let next = k + 1 < text.ayahCount ? solo.ayahStarts[k + 1] : solo.duration
            let mid = (solo.ayahStarts[k] + solo.fade + next - StudioTimeline.swap) / 2
            XCTAssertEqual(solo.ayahOpacity(k, at: mid), 1, accuracy: 0.0001, "الآية \(k)")
            XCTAssertEqual(solo.currentAyah(at: mid), k)
        }
        XCTAssertEqual(solo.ayahOpacity(0, at: solo.duration), 0, accuracy: 0.0001)
        XCTAssertEqual(solo.ayahOpacity(text.ayahCount - 1, at: solo.duration), 1, accuracy: 0.0001)
        // وشفافيةُ الكلمة هي شفافيةُ آيتها.
        XCTAssertEqual(solo.opacity(word: 0, at: solo.duration), 0, accuracy: 0.0001)
        XCTAssertEqual(solo.opacity(word: text.words.count - 1, at: solo.duration), 1, accuracy: 0.0001)
    }

    func testASingleAyahIsNeverSolo() {
        let text = StudioText(passage: StudioPassage(surah: 2, from: 255, to: 255), font: .naskh)
        XCTAssertFalse(StudioTimeline(text: text, motion: .byAyah).solo)
    }

    @MainActor
    func testSoloLayoutIsLargerAndHoldsEveryAyah() throws {
        let passage = StudioPassage(surah: 93, from: 1, to: 11)
        for font in StudioFont.available {
            let text = StudioText(passage: passage, font: font)
            var design = StudioDesign()
            design.passage = passage
            design.font = font
            design.motion = .byAyah
            XCTAssertTrue(AyahStudioCanvas.isSolo(text: text, design: design))
            let box = AyahStudioCanvas.textBox(design: design, width: 360)
            let whole = AyahStudioCanvas.fontSize(text: text.string, design: design, width: 360)
            let solo = AyahStudioCanvas.soloFontSize(text: text, design: design, width: 360)
            XCTAssertGreaterThan(solo, whole, "الآية وحدها أكبر من المقطع مجتمعًا")
            let stage = AyahStudioCanvas.soloHeight(text: text, design: design, width: 360)
            XCTAssertLessThanOrEqual(stage, box.height)
            for k in 0..<text.ayahCount {
                let height = try XCTUnwrap(AyahStudioCanvas.textHeight(text.ayahString(k), font: font,
                                                                       size: solo, width: box.width))
                XCTAssertLessThanOrEqual(height, stage, "\(font.rawValue) الآية \(k)")
            }
            XCTAssertTrue(AyahStudioCanvas.isReadable(text: text, design: design))
            design.motion = .fade
            XCTAssertFalse(AyahStudioCanvas.isSolo(text: text, design: design))
        }
    }

    // MARK: التلاوة

    func testVoiceDrivesTheTimeline() {
        let text = StudioText(passage: StudioPassage(surah: 112, from: 1, to: 4), font: .naskh)
        let voice = [3.0, 2.5, 4.0, 3.5]
        for motion in StudioMotion.allCases where motion.isAnimated {
            let t = StudioTimeline(text: text, motion: motion, voice: voice)
            XCTAssertTrue(t.voiced)
            XCTAssertEqual(t.ayahStarts.count, 4)
            XCTAssertEqual(t.ayahStarts[0], StudioTimeline.lead, accuracy: 1e-9)
            for k in 1..<4 { XCTAssertEqual(t.ayahStarts[k] - t.ayahStarts[k - 1], voice[k - 1], accuracy: 1e-9) }
            XCTAssertEqual(t.duration, StudioTimeline.lead + voice.reduce(0, +) + StudioTimeline.voiceHold, accuracy: 1e-9)
            XCTAssertEqual(t.starts, t.starts.sorted(), motion.rawValue)
            XCTAssertEqual(t.opacity(word: text.words.count - 1, at: t.duration), 1, motion.rawValue)
        }
        // كلمةً كلمة: كل كلمةٍ تبدأ داخل تلاوة آيتها لا قبلها ولا بعدها.
        let byWord = StudioTimeline(text: text, motion: .byWord, voice: voice)
        for k in 0..<4 {
            let range = text.wordRange(ofAyah: k)!
            XCTAssertEqual(byWord.starts[range.lowerBound], byWord.ayahStarts[k], accuracy: 1e-9)
            for i in range {
                XCTAssertGreaterThanOrEqual(byWord.starts[i], byWord.ayahStarts[k])
                XCTAssertLessThan(byWord.starts[i], byWord.ayahStarts[k] + voice[k])
            }
        }
        // آيةً آية: كلمات الآية تظهر مع أول تلاوتها.
        let byAyah = StudioTimeline(text: text, motion: .byAyah, voice: voice)
        for k in 0..<4 { for i in text.wordRange(ofAyah: k)! { XCTAssertEqual(byAyah.starts[i], byAyah.ayahStarts[k]) } }
    }

    func testAVoiceThatDoesNotMatchTheTextIsIgnored() {
        let text = StudioText(passage: StudioPassage(surah: 112, from: 1, to: 4), font: .naskh)
        let plain = StudioTimeline(text: text, motion: .byAyah)
        for bad in [[3.0, 2.0], [], [1, 2, 0, 4], [1, 2, -1, 4]] as [[Double]] {
            let t = StudioTimeline(text: text, motion: .byAyah, voice: bad)
            XCTAssertFalse(t.voiced)
            XCTAssertEqual(t, plain)
        }
        XCTAssertFalse(StudioTimeline(text: text, motion: .still, voice: [1, 1, 1, 1]).voiced)
        XCTAssertEqual(StudioTimeline(text: text, motion: .still, voice: [1, 1, 1, 1]).duration, 0)
    }

    func testVoiceFilesAreNamedAsTheReaderNamesThem() {
        let reciter = AyahReciters.all[0]
        let ref = AyahRef(surah: 2, ayah: 255)
        XCTAssertEqual(StudioVoiceLoader.fileName(ref), "002255.mp3")
        XCTAssertEqual(StudioVoiceLoader.remote(ref, reciter: reciter)?.absoluteString,
                       "https://everyayah.com/data/\(reciter.id)/002255.mp3")
        let local = StudioVoiceLoader.local(ref, reciter: reciter)
        XCTAssertEqual(local.lastPathComponent, "002255.mp3")
        XCTAssertEqual(local.deletingLastPathComponent().lastPathComponent, reciter.id)
        XCTAssertTrue(local.path.contains("/Caches/"), "تلاوةُ الاستوديو مؤقتة لا تُنسخ احتياطيًّا")
    }

    func testAVoiceLongerThanAClipIsNotUsed() {
        let passage = StudioPassage(surah: 112, from: 1, to: 4)
        let url = URL(fileURLWithPath: "/dev/null")
        let fine = StudioVoiceTrack(passage: passage, reciter: AyahReciters.all[0],
                                    files: [url, url, url, url], durations: [30, 30, 30, 30])
        XCTAssertFalse(fine.tooLong)
        let long = StudioVoiceTrack(passage: passage, reciter: AyahReciters.all[0],
                                    files: [url, url, url, url], durations: [40, 40, 40, 31])
        XCTAssertTrue(long.tooLong)
        XCTAssertEqual(long.total, 151, accuracy: 1e-9)
    }

    /// نغمةٌ قصيرة تُكتب ملفًّا صوتيًّا — تقوم مقام تسجيل آيةٍ بلا شبكة.
    private func tone(seconds: Double, in directory: URL, name: String) throws -> URL {
        let url = directory.appendingPathComponent(name)
        let format = try XCTUnwrap(AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 1))
        let file = try AVAudioFile(forWriting: url, settings: [
            AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44_100, AVNumberOfChannelsKey: 1,
        ])
        let frames = AVAudioFrameCount(seconds * 44_100)
        let buffer = try XCTUnwrap(AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames))
        buffer.frameLength = frames
        let samples = try XCTUnwrap(buffer.floatChannelData?[0])
        for i in 0..<Int(frames) { samples[i] = Float(sin(Double(i) * 2 * .pi * 440 / 44_100)) * 0.3 }
        try file.write(from: buffer)
        return url
    }

    @MainActor
    func testVideoExportCarriesTheVoice() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("athar-voice-test-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }

        var design = StudioDesign()
        design.passage = StudioPassage(surah: 108, from: 1, to: 3)
        design.motion = .byAyah
        design.aspect = .square
        design.font = .naskh
        let text = StudioText(passage: design.passage, font: design.font)

        var files: [URL] = []
        var durations: [Double] = []
        for (k, seconds) in [1.2, 0.8, 1.0].enumerated() {
            let url = try tone(seconds: seconds, in: directory, name: "ayah-\(k).m4a")
            files.append(url)
            durations.append(try await StudioVoiceLoader.duration(of: url))
        }
        let voice = StudioVoiceTrack(passage: design.passage, reciter: AyahReciters.all[0],
                                     files: files, durations: durations)
        let timeline = StudioTimeline(text: text, motion: design.motion, voice: voice.durations)
        XCTAssertTrue(timeline.voiced)
        XCTAssertTrue(timeline.solo)

        // التركيبة: الآيات متتابعةٌ عند لحظاتها، بلا إزاحةٍ ولا تداخل.
        let composition = try await voice.composition(starts: timeline.ayahStarts)
        let lane = try XCTUnwrap(composition.tracks(withMediaType: .audio).first)
        let voiced = lane.segments.filter { !$0.isEmpty }
        XCTAssertEqual(voiced.count, 3)
        for (k, segment) in voiced.enumerated() {
            XCTAssertEqual(segment.timeMapping.target.start.seconds, timeline.ayahStarts[k], accuracy: 0.01)
        }
        XCTAssertEqual(composition.duration.seconds, StudioTimeline.lead + durations.reduce(0, +), accuracy: 0.05)

        let url = try await AyahStudioExporter.video(design: design, text: text, photo: nil, voice: voice) { _ in }
        defer { try? FileManager.default.removeItem(at: url) }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration).seconds
        XCTAssertEqual(duration, timeline.duration, accuracy: 0.25)
        let video = try await asset.loadTracks(withMediaType: .video)
        XCTAssertEqual(video.count, 1)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        let sound = try XCTUnwrap(audio.first, "المقطع بلا مسار صوتي")
        let range = try await sound.load(.timeRange)
        XCTAssertGreaterThan(range.duration.seconds, durations.reduce(0, +) - 0.2)
        XCTAssertLessThanOrEqual(range.end.seconds, timeline.duration + 0.2)
        let formats = try await sound.load(.formatDescriptions)
        XCTAssertEqual(formats.first.map { CMFormatDescriptionGetMediaSubType($0) }, kAudioFormatMPEG4AAC,
                       "الصوت AAC: MP3 داخل MP4 لا تقبله كل التطبيقات")
    }

    @MainActor
    func testAVoiceForOtherAyahsIsLeftOutOfTheVideo() async throws {
        var design = StudioDesign()
        design.passage = StudioPassage(surah: 108, from: 1, to: 3)
        design.motion = .fade
        design.aspect = .square
        design.font = .naskh
        let text = StudioText(passage: design.passage, font: design.font)
        // تلاوةُ آيتين لنصٍّ من ثلاث: لا تُكتب، والمقطع بتوقيته المقدَّر.
        let stray = StudioVoiceTrack(passage: StudioPassage(surah: 108, from: 1, to: 2), reciter: AyahReciters.all[0],
                                     files: [URL(fileURLWithPath: "/dev/null"), URL(fileURLWithPath: "/dev/null")],
                                     durations: [1, 1])
        let url = try await AyahStudioExporter.video(design: design, text: text, photo: nil, voice: stray) { _ in }
        defer { try? FileManager.default.removeItem(at: url) }
        let asset = AVURLAsset(url: url)
        let audio = try await asset.loadTracks(withMediaType: .audio)
        XCTAssertTrue(audio.isEmpty)
        let duration = try await asset.load(.duration).seconds
        XCTAssertEqual(duration, StudioTimeline(text: text, motion: .fade).duration, accuracy: 0.2)
    }

    // MARK: لون النص

    func testNamedInksKeepTheirColours() {
        XCTAssertEqual(StudioInk.white.hex, 0xFFFFFF)
        XCTAssertEqual(StudioInk.ink.hex, 0x1C211D)
        XCTAssertEqual(StudioInk.white.title, "أبيض")
        XCTAssertNil(StudioInk(hex: 0x123456).title)
        XCTAssertEqual(StudioInk(hex: 0xFF123456).hex, 0x123456, "لا شفافية في اللون")
    }

    func testInkDarknessFollowsLuminance() {
        XCTAssertEqual(StudioInk.white.luminance, 1, accuracy: 1e-6)
        XCTAssertEqual(StudioInk(hex: 0x000000).luminance, 0, accuracy: 1e-6)
        XCTAssertTrue(StudioInk.ink.isDark)
        XCTAssertTrue(StudioInk(hex: 0x1B2748).isDark)
        for light in [StudioInk.white, .cream, .gold] { XCTAssertFalse(light.isDark) }
    }

    func testHueConstructorHitsThePrimaries() {
        XCTAssertEqual(StudioInk(hue: 0, saturation: 1, brightness: 1).hex, 0xFF0000)
        XCTAssertEqual(StudioInk(hue: 120, saturation: 1, brightness: 1).hex, 0x00FF00)
        XCTAssertEqual(StudioInk(hue: 240, saturation: 1, brightness: 1).hex, 0x0000FF)
        XCTAssertEqual(StudioInk(hue: 360, saturation: 1, brightness: 1).hex, 0xFF0000)
        XCTAssertEqual(StudioInk(hue: 200, saturation: 0, brightness: 1).hex, 0xFFFFFF)
        XCTAssertEqual(StudioInk(hue: 200, saturation: 1, brightness: 0).hex, 0x000000)
    }

    func testThePaletteIsAFullEvenTable() {
        let palette = StudioInk.palette
        XCTAssertEqual(palette.count, 7, "صفُّ الرماديات وستُّ درجات")
        XCTAssertTrue(palette.allSatisfy { $0.count == StudioInk.paletteHues.count })
        let all = palette.flatMap { $0 }
        XCTAssertEqual(Set(all).count, all.count, "لا لونَ مكرّرًا في الجدول")
        XCTAssertEqual(palette[0].first, .white)
        XCTAssertEqual(palette[0].last?.hex, 0x000000)
        // كل عمودٍ يعمق من أعلاه إلى أسفله.
        for column in 0..<StudioInk.paletteHues.count {
            let tones = palette.dropFirst().map { $0[column].luminance }
            XCTAssertEqual(tones, tones.sorted(by: >), "العمود \(column)")
        }
    }

    func testSuggestionsSuitTheBackdrop() {
        for backdrop in StudioBackdrop.allCases {
            let suggested = StudioInk.suggested(for: backdrop, photo: false)
            XCTAssertGreaterThanOrEqual(suggested.count, 5, backdrop.rawValue)
            XCTAssertEqual(Set(suggested).count, suggested.count, "\(backdrop.rawValue): مقترحٌ مكرّر")
            // الفاتحة يليق بها الداكن، والداكنة الفاتح.
            XCTAssertTrue(suggested.allSatisfy { $0.isDark == backdrop.isLight }, backdrop.rawValue)
            XCTAssertEqual(backdrop.tint.isDark, backdrop.isLight)
        }
        let photo = StudioInk.suggested(for: .night, photo: true)
        XCTAssertTrue(photo.contains(.white))
        XCTAssertTrue(photo.contains(.ink), "فوق الصورة الطرفان معًا")
        XCTAssertEqual(Set(photo).count, photo.count)
    }

    @MainActor
    func testAnyInkRendersAnImage() throws {
        var design = StudioDesign()
        design.font = .naskh
        design.aspect = .square
        let text = StudioText(passage: design.passage, font: design.font)
        for ink in [StudioInk.palette[3][2], StudioInk(Color(red: 0.2, green: 0.6, blue: 0.9)), .ink] {
            design.ink = ink
            XCTAssertNotNil(AyahStudioExporter.image(design: design, text: text, photo: nil))
        }
        XCTAssertEqual(StudioInk(Color(red: 1, green: 0, blue: 0)).hex, 0xFF0000)
    }
}
