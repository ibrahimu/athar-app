import Foundation
import Speech
import AVFoundation

/// التسميع: يستمع لقراءتك ويعيد النصّ المتعرَّف عليه لحظيًّا — على الجهاز حين يتوفّر ذلك.
@MainActor
final class TasmiEngine: NSObject, ObservableObject {
    static let shared = TasmiEngine()

    @Published private(set) var transcript = ""
    @Published private(set) var listening = false
    @Published private(set) var authorized = false
    @Published private(set) var onDevice = false
    @Published var error: String?

    private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "ar-SA"))
    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    /// جيل الاستماع: إلغاء المهمّة السابقة يصل ردُّه بعد بدء التالية، فلا يجوز أن يوقفها
    /// أو يكتب نصّها وخطأها. يزيد مع كل بدءٍ وإيقاف.
    private var generation = 0

    var available: Bool { recognizer?.isAvailable ?? false }

    func requestAuthorization() async -> Bool {
        let speech = await withCheckedContinuation { c in SFSpeechRecognizer.requestAuthorization { c.resume(returning: $0) } }
        guard speech == .authorized else { authorized = false; error = "التعرّف على الكلام غير مسموح. فعّله من إعدادات الجهاز ← أثر."; return false }
        let mic = await AVAudioApplication.requestRecordPermission()
        guard mic else { authorized = false; error = "الميكروفون غير مسموح. فعّله من إعدادات الجهاز ← أثر."; return false }
        authorized = true
        return true
    }

    func start() {
        guard !listening, let recognizer, recognizer.isAvailable else { error = "التعرّف على العربية غير متاح على هذا الجهاز الآن."; return }
        // بلا إذنٍ لا يُمحى الخطأ: كان مسحُه أوّلَ شيء يبتلع الرسالة الوحيدة التي
        // تدلّ على العلاج، ثم يفشل التعرّف صامتًا.
        guard authorized else { return }
        error = nil; transcript = ""
        // الإذاعة أيضًا: فئة التسجيل تُسكت مشغّلها وتترك الواجهة على بثّ «يعمل» بلا صوت.
        Recitation.shared.pause(); AyahAudio.shared.stop(); RadioPlayer.shared.pause()
        let session = AVAudioSession.sharedInstance()
        do {
            // فئة التسجيل لا تقبل duckOthers (تخصّ فئات التشغيل) فكان الضبط يفشل على بعض الأجهزة.
            try session.setCategory(.record, mode: .measurement, options: [])
            try session.setActive(true, options: .notifyOthersOnDeactivation)
        } catch { self.error = "تعذّر فتح الميكروفون."; return }

        let req = SFSpeechAudioBufferRecognitionRequest()
        req.shouldReportPartialResults = true
        req.taskHint = .dictation
        if recognizer.supportsOnDeviceRecognition { req.requiresOnDeviceRecognition = true; onDevice = true } else { onDevice = false }
        request = req

        let input = engine.inputNode
        let format = input.outputFormat(forBus: 0)
        // بلا مدخلٍ (مكالمة، أو تطبيقٌ آخر يمسك الميكروفون) تأتي الصيغة صفرية فيُسقط المحرّكُ التطبيق.
        guard format.sampleRate > 0, format.channelCount > 0 else {
            request = nil
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            self.error = "تعذّر فتح الميكروفون."; return
        }
        input.removeTap(onBus: 0)
        // الطلب المحلّي لا خاصية الكائن: خيط الصوت لا يقرأ حالة الخيط الرئيس.
        input.installTap(onBus: 0, bufferSize: 2048, format: format) { buffer, _ in req.append(buffer) }
        engine.prepare()
        do { try engine.start() } catch {
            // لا نترك اللاقط مثبَّتًا والجلسة مفتوحة إن فشل التشغيل.
            input.removeTap(onBus: 0); request = nil
            try? session.setActive(false, options: .notifyOthersOnDeactivation)
            self.error = "تعذّر تشغيل الصوت."; return
        }
        listening = true
        generation += 1
        let gen = generation
        task = recognizer.recognitionTask(with: req) { [weak self] result, err in
            Task { @MainActor in
                guard let self, gen == self.generation else { return }
                if let result { self.transcript = result.bestTranscription.formattedString }
                // الخطأ كان يُفحص للإيقاف ولا يُقال: فيصمت التسميع بلا نتيجةٍ ولا سبب.
                // والتعرّف خارج الجهاز يحتاج شبكة، فيُفرَّق بين علّتها وعلّة غيرها.
                if let err, self.transcript.isEmpty {
                    self.error = self.onDevice
                        ? "تعذّر التعرّف على الصوت. أعد المحاولة في مكانٍ أهدأ."
                        : "تعذّر التعرّف — يحتاج اتصالًا بالإنترنت على هذا الجهاز."
                    _ = err
                }
                if err != nil || (result?.isFinal ?? false) { self.stop() }
            }
        }
    }

    /// يمسح النصّ والخطأ قبل آية جديدة، وإلا حُوسبت الآية التالية على ما نُطق في السابقة.
    func reset() {
        stop()
        transcript = ""; error = nil
    }

    func stop() {
        guard listening else { return }
        generation += 1
        engine.inputNode.removeTap(onBus: 0)
        engine.stop()
        request?.endAudio()
        task?.cancel(); task = nil; request = nil
        listening = false
        AudioSessionGate.deactivateIfIdle()
    }
}
