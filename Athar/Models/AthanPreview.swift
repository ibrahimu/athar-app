import Foundation
import AVFoundation

/// بوّابة واحدة لإطفاء جلسة الصوت: لا تُطفأ وأيُّ مشغّلٍ من مشغّلات التطبيق ما زال يعمل،
/// وإلا سكت ما يعمل وواجهته تقول إنه يعمل.
@MainActor
enum AudioSessionGate {
    static func deactivateIfIdle() {
        guard !Recitation.shared.isPlaying,
              !AyahAudio.shared.isActive,
              !RadioPlayer.shared.isPlaying,
              !DhikrAudio.shared.playing,
              AthanPreview.shared.playing == nil,
              !TasmiEngine.shared.listening else { return }
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }
}

/// يسمع المستخدم الأذان كاملًا قبل اختياره — مشغّل صغير مستقلّ عن التلاوة.
@MainActor
final class AthanPreview: NSObject, ObservableObject, AVAudioPlayerDelegate {
    static let shared = AthanPreview()

    @Published private(set) var playing: AthanSound?
    private var player: AVAudioPlayer?
    private var audioObserver: NSObjectProtocol?
    /// إعلاننا نحن عن البدء لا يُسكتنا.
    private var announcing = false

    private override init() {
        super.init()
        // صوتٌ آخر بدأ (من شاشة القفل أو CarPlay): نسكت كي لا يُطفئ انتهاؤنا جلستَه.
        audioObserver = NotificationCenter.default.addObserver(
            forName: .atharAudioStarted, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, !self.announcing else { return }
                self.stop()
            }
        }
    }

    func toggle(_ sound: AthanSound) {
        if playing == sound { stop() } else { play(sound) }
    }

    func play(_ sound: AthanSound) {
        stop()
        guard let name = sound.fileName,
              let url = Bundle.main.url(forResource: name + "-full", withExtension: "m4a") else { return }
        Recitation.shared.pause()                     // لا يتداخل صوتان
        AyahAudio.shared.stop()                       // ولا الأذان فوق تلاوة الآية
        RadioPlayer.shared.pause()                    // ولا فوق الإذاعة
        // مشغّل «البث المباشر» لا يعرفه محرّكٌ منّا، وهذا المحرّك لم يكن يُخبره،
        // فيبقى بثّ الحرمين الشريفين يُسمع تحت الأذان.
        announcing = true
        NotificationCenter.default.post(name: .atharAudioStarted, object: nil)
        announcing = false
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .default)
        try? session.setActive(true)
        guard let p = try? AVAudioPlayer(contentsOf: url) else { return }
        p.delegate = self
        p.play()
        player = p
        playing = sound
    }

    func stop() {
        player?.stop()
        player = nil
        guard playing != nil else { return }
        playing = nil
        // إغلاق الجلسة يعيد صوت التطبيقات الأخرى (موسيقى المستخدم) الذي خفضناه،
        // ولا يُغلق إن كان مشغّلٌ آخر يملك الجلسة.
        AudioSessionGate.deactivateIfIdle()
    }

    /// يُستدعى عند ذهاب التطبيق للخلفية: الاستماع تجربةٌ لا تلاوة، فلا يستمرّ خلف الشاشة
    /// وإن كان UIBackgroundModes: audio يسمح بذلك للتلاوة.
    func stopIfBackgrounded() { stop() }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in self.stop() }
    }
}
