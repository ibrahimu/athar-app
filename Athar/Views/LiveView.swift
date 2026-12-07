import SwiftUI
import WebKit
import UIKit

/// البثّ المباشر: قناتا الحرمين الرسميتان (مشغّل YouTube المضمّن) وإذاعة القرآن الكريم صوتًا.
/// لا يُفتح اتصال إلا بفتح هذا القسم (المشغّلان) أو بضغطة «تشغيل» (الإذاعة)،
/// ويُهدم المشغّل بمغادرة الشاشة ما لم يكن المستخدم قد شرع في مشاهدته.
struct LiveView: View {
    @EnvironmentObject private var store: AtharStore
    var isRootTab = false

    private var tint: Color { Theme.accent(for: "sea") }

    var body: some View {
        ZStack {
            AtharBackground(tint: tint, secondary: Theme.gold)
            ScrollView {
                VStack(spacing: 18) {
                    intro.appearStagger(0)
                    ForEach(Array(LiveSource.all.filter(\.isVideo).enumerated()), id: \.element.id) { i, src in
                        LiveVideoCard(source: src, tint: tint, live: Theme.danger)
                            .appearStagger(i + 1)
                    }
                    LiveRadioCard(source: .radio, tint: tint, live: Theme.danger)
                        .appearStagger(3)
                    // المؤقّت للقسم كلّه لا للإذاعة وحدها: انطفاؤه يُسكت الإذاعة ويوقف الفيديو معها.
                    LiveSleepRow(tint: tint).appearStagger(4)
                    footer.appearStagger(5)
                }
                .padding(.horizontal, Theme.gutter)
                .padding(.top, 8)
                .padding(.bottom, 34)
                .readableWidth(560)
            }
            .scrollIndicators(.hidden)
            .modifier(PaperTopEdge())
        }
        .navigationTitle(loc("البث المباشر"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar(isRootTab ? .visible : .hidden, for: .tabBar)
    }

    private var intro: some View {
        HStack(alignment: .top, spacing: 12) {
            IconChip(icon: "dot.radiowaves.left.and.right", tint: tint, size: .md)
            Text(loc("بثّ الحرمين الشريفين من قناتيهما الرسميتين، وإذاعة القرآن الكريم — بثّ حيّ يحتاج اتصالًا بالإنترنت."))
                .font(Theme.display(13))
                .foregroundStyle(Theme.inkSoft)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 4)
    }

    private var footer: some View {
        Text(loc("مشغّل الفيديو من YouTube (Google) وتنطبق عليه سياسة خصوصيته من لحظة فتح القسم. لا يحتفظ التطبيق بأي بيانات تصفّح بعد إغلاقه، وقد تحتفظ Google ببيانات وفق سياستها. الإذاعة بثّ رسمي من هيئة الإذاعة والتلفزيون، ولا يبدأ الاتصال إلا عند ضغط زر التشغيل."))
            .font(Theme.display(11))
            .foregroundStyle(Theme.inkFaint)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
    }
}

// MARK: - شارة «مباشر»

/// نقطة حمراء وكلمة — اللون يُمرَّر قيمةً ليُعاد رسمها مع تبديل الطابع.
private struct LivePill: View {
    var color: Color

    var body: some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 6, height: 6)
            Text(loc("مباشر"))
        }
        // 11 هو الحدّ الأدنى للتسميات في نظام التصميم — مطابق لشارة الإذاعة.
        .font(Theme.display(11, weight: .semibold))
        .foregroundStyle(color)
        .padding(.horizontal, 8).padding(.vertical, 4)
        .background(Capsule().fill(color.opacity(0.12)))
    }
}

// MARK: - بطاقة فيديو

/// بوابة الهدم: هل شرع المستخدم يشاهد؟ رابط التضمين بلا تشغيل تلقائي، فلا يبدأ البثّ إلا
/// بلمسةٍ داخل المشغّل — واللمسة وحدها هي الفارق بين مشغّلٍ خامل يُهدم وبثٍّ يسمعه صاحبه
/// فلا يُقطع. لا تُنشر التغيّرات: هذه معرفةٌ للهدم لا للعرض، ونشرها يعيد رسم البطاقة بلا داعٍ.
private final class LivePlayerGate: ObservableObject {
    var engaged = false
}

private struct LiveVideoCard: View {
    let source: LiveSource
    var tint: Color
    var live: Color
    /// رابط التضمين بعد استخراج معرّف البثّ الجاري.
    @State private var embed: URL?
    /// تعذّر البثّ: لم يُستخرج معرّفه، أو أبلغ المشغّل نفسه بخطأ. يُعرض بديلٌ عربي
    /// بدل شاشة YouTube السوداء برسالتها الإنجليزية، وتُخفى شارة «مباشر» فلا تكذب.
    @State private var unavailable = false
    @Environment(\.openURL) private var openURL
    /// الشاشة معروضة الآن؟ نحتاجه لنعيد بناء المشغّل عند العودة من الخلفية،
    /// ولا نبنيه لشاشةٍ غادرها المستخدم.
    @State private var visible = false
    @StateObject private var gate = LivePlayerGate()
    @EnvironmentObject private var store: AtharStore
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        AtharCard(padding: 14, tint: tint) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 12) {
                    IconChip(icon: cardIcon, tint: tint, size: .md)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(source.title)
                            .font(Theme.display(16, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(source.subtitle)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 6)
                    if !unavailable { LivePill(color: live) }
                }
                ZStack {
                    if let url = embed {
                        RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Color.black)
                        LiveWebView(url: url, gate: gate) {
                            // خطأ من المشغّل (لا يُضمَّن، أو انتهى البثّ): يُهدم ويحلّ البديل محلّه.
                            embed = nil
                            unavailable = true
                        }
                    } else if unavailable {
                        unavailablePanel
                    } else {
                        resolvingPanel
                    }
                }
                .aspectRatio(16 / 9, contentMode: .fit)
                .clipShape(RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous))
                .task { await load() }
                Text(loc("المصدر: قناة %1$@ الرسمية على YouTube", source.channelName))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .onAppear { visible = true }
        // مشغّل YouTube لا يعلم أنّ الشاشة غُودرت: يبقى حيًّا وراءها يخزّن البثّ، وقد يُبقي
        // التطبيق يعمل في الخلفية (وضع الصوت مفتوح من أجل الإذاعة). فنهدم ما لم يشرع
        // المستخدم في مشاهدته — أمّا بثّ يسمعه فلا يقطعه خروجٌ من الشاشة ولا انتقالٌ إلى الخلفية.
        .onDisappear {
            visible = false
            releaseIfIdle()
        }
        .onChange(of: scenePhase) { _, phase in
            switch phase {
            case .background: releaseIfIdle()
            // هُدم المشغّل ونحن في الخلفية، فلولا إعادة بنائه لعاد المستخدم إلى دوّارة انتظار لا تنتهي.
            case .active: if visible, embed == nil { Task { await load() } }
            default: break
            }
        }
    }

    private var cardIcon: String { source.id == "makkah" ? "building.columns.fill" : "moon.stars.fill" }

    /// ما يُرى في إطار المشغّل ريثما يُستخرج معرّف البثّ — لا مستطيلًا أسود صامتًا.
    private var resolvingPanel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(tint.opacity(0.08))
            VStack(spacing: 10) {
                Image(systemName: cardIcon)
                    .font(.system(size: 26, weight: .medium))
                    .foregroundStyle(tint.opacity(0.7))
                HStack(spacing: 8) {
                    ProgressView().controlSize(.small).tint(tint)
                    Text(loc("جارٍ فتح البث…"))
                }
                .font(Theme.display(12))
                .foregroundStyle(Theme.inkSoft)
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// البديل العربي حين يتعذّر البثّ: يحيل إلى صفحة البثّ الحيّ للقناة نفسها على YouTube.
    private var unavailablePanel: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Theme.Radius.md, style: .continuous).fill(Theme.surfaceAlt)
            VStack(spacing: 10) {
                Image(systemName: "play.slash.fill")
                    .font(.system(size: 22, weight: .medium))
                    .foregroundStyle(Theme.inkFaint)
                Text(loc("البث غير متاح الآن"))
                    .font(Theme.display(14, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                if let url = source.liveURL {
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        openURL(url)
                    } label: {
                        HStack(spacing: 6) {
                            Text(loc("افتحه في YouTube"))
                            Image(systemName: "arrow.up.forward").font(.system(size: 11, weight: .bold))
                        }
                        .font(Theme.display(13, weight: .semibold))
                        .softButton(tint)
                        .frame(maxWidth: 220)
                    }
                    .pressable()
                }
            }
            .padding(14)
        }
    }

    /// يُستخرج معرّف البثّ الجاري ثم يُبنى المشغّل — مرّة واحدة ما دام قائمًا.
    /// وتعذّرٌ سابق يُعاد امتحانه مع كل ظهور: البثّ المنقطع قد عاد.
    private func load() async {
        guard embed == nil, case .youtubeChannel(let channel) = source.kind else { return }
        gate.engaged = false   // مشغّل جديد لم تُلمَس شاشته بعد
        unavailable = false
        let id = await LiveSource.resolveLiveVideoId(channel: channel)
        // من غادر الشاشة قبل أن يعود الجواب أُلغي طلبه فعاد فارغًا: لا يُبنى له مشغّلٌ لا يراه،
        // ويبقى `embed` فارغًا ليُعاد الاستخراج عند عودته.
        guard !Task.isCancelled, visible else { return }
        if let id, let u = LiveSource.embedURL(videoId: id) { embed = u }
        // تعذّر استخراج المعرّف لا يعني أن البثّ منقطع: تضمين القناة يعمل لبعض القنوات،
        // فيُجرَّب أولًا، وإن أبلغ المشغّل بخطأ حلّ البديل العربي محلّه.
        else if let u = source.embedURL { embed = u }
        else { unavailable = true }
    }

    /// إفراغ الحالة يسرّح WKWebView (dismantleUIView) فينقطع تنزيله وتُغلق عملية محتواه.
    private func releaseIfIdle() {
        guard !gate.engaged, embed != nil else { return }
        embed = nil
    }
}

/// مشغّل YouTube المضمّن: يُحمَّل الرابط مرة واحدة عند الإنشاء، ويعمل داخل البطاقة بلا ملء الشاشة الإجباري.
private struct LiveWebView: UIViewRepresentable {
    let url: URL
    let gate: LivePlayerGate
    /// يُنادى حين يُبلغ مشغّل YouTube بخطأ (onError) — فيُبدَّل البديلُ العربي برسالته الإنجليزية.
    var onUnavailable: () -> Void = {}

    func makeCoordinator() -> Coordinator { Coordinator(gate: gate) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // مخزن غير دائم: لا تبقى كعكات Google ومعرّفاته بعد إغلاق القسم — كما تعد سياسة الخصوصية.
        config.websiteDataStore = .nonPersistent()
        context.coordinator.onUnavailable = onUnavailable
        config.userContentController.add(context.coordinator, name: Coordinator.errorChannel)
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .clear
        web.scrollView.backgroundColor = .clear
        web.scrollView.isScrollEnabled = false
        web.scrollView.bounces = false
        // لا يُحمَّل رابط التضمين مباشرةً: YouTube يرفضه بلا مُحيل («خطأ 153 — إعداد المشغّل غير صالح»)،
        // فيُضمَّن في صفحة صغيرة لها أصلٌ حقيقي (موقع التطبيق) داخل iframe، وتُفعَّل واجهة JS لإيقافه.
        let src = url.absoluteString + "&enablejsapi=1&origin=https://ibrahimu.github.io"
        let html = """
        <!doctype html><html><head><meta name="viewport" content="width=device-width,initial-scale=1">
        <style>html,body{margin:0;background:transparent;height:100%;overflow:hidden}iframe{position:absolute;inset:0;width:100%;height:100%;border:0}</style>
        </head><body><iframe id="p" src="\(src)" allow="autoplay; encrypted-media; picture-in-picture" allowfullscreen playsinline></iframe>
        <script>
        // بروتوكول واجهة المشغّل (enablejsapi) بلا تحميل مكتبتها: «listening» يطلب أحداثه،
        // ومنها onError حين لا يُضمَّن الفيديو أو انتهى بثّه — فيُبلَّغ التطبيق ليعرض بديله العربي.
        var p=document.getElementById('p');
        function listen(){p.contentWindow.postMessage(JSON.stringify({event:'listening',id:'p',channel:'widget'}),'*');}
        p.addEventListener('load',function(){listen();setTimeout(listen,1500);});
        window.addEventListener('message',function(e){
          if(e.origin!=='https://www.youtube-nocookie.com'&&e.origin!=='https://www.youtube.com')return;
          var d;try{d=typeof e.data==='string'?JSON.parse(e.data):e.data;}catch(x){return;}
          if(d&&d.event==='onError'){window.webkit.messageHandlers.\(Coordinator.errorChannel).postMessage(String(d.info));}
        });
        </script></body></html>
        """
        web.loadHTMLString(html, baseURL: URL(string: "https://ibrahimu.github.io/athar-app/"))
        context.coordinator.attach(web)
        return web
    }

    // لا إعادة تحميل مع كل إعادة رسم — البثّ يبقى كما تركه المستخدم.
    func updateUIView(_ uiView: WKWebView, context: Context) {}

    static func dismantleUIView(_ uiView: WKWebView, coordinator: Coordinator) {
        coordinator.detach()
        // التسريح وحده لا يوقف ما بدأ: نقطع التحميل ونفرغ الصفحة، فيموت المشغّل داخلها
        // ولا تبقى عملية المحتوى تنزّل بثًّا لا أحد يراه.
        uiView.stopLoading()
        uiView.loadHTMLString("", baseURL: nil)
    }

    /// محرّكات الصوت (الإذاعة والتلاوة والآية) لا تعرف صفحة الويب، فتُعلن بدءها إشعارًا
    /// ونوقف نحن الفيديو — وإلا سُمع صوتان معًا وعرضت شاشة القفل الإذاعة بينما YouTube يصدح.
    /// وكذلك انطفاء مؤقّت النوم: مَن نام على بثّ الحرم لا يوقظه الفيديو يعمل إلى الفجر.
    /// وهو أيضًا من يرصد لمسة المستخدم على المشغّل ليرفع بوابة الهدم.
    final class Coordinator: NSObject, UIGestureRecognizerDelegate, WKScriptMessageHandler {
        static let errorChannel = "atharPlayerError"
        var onUnavailable: () -> Void = {}

        /// المشغّل داخل iframe من أصلٍ آخر فلا نصل إلى عنصر الفيديو؛ نرسل أمر الإيقاف عبر واجهة YouTube.
        private static let pauseScript = "document.getElementById('p')?.contentWindow.postMessage(JSON.stringify({event:'command',func:'pauseVideo',args:[]}), '*')"

        private weak var web: WKWebView?
        private var observers: [NSObjectProtocol] = []
        /// البوابة تعيش في البطاقة لا هنا، فتبقى معرفتها بعد تسريح هذا المنسّق.
        private let gate: LivePlayerGate

        init(gate: LivePlayerGate) {
            self.gate = gate
            super.init()
        }

        func attach(_ web: WKWebView) {
            self.web = web
            // المشغّل داخل iframe من أصلٍ آخر فلا نقرأ حالته؛ واللمسة أصدق ما نملك:
            // لا تشغيل تلقائي، فمن لمس فقد شرع يشاهد. مُميِّز ضغطٍ بلا مدّة يلتقط اللمسة
            // من أوّلها ولا يبتلعها عن الصفحة، فيبقى المشغّل يستجيب كما هو.
            let touch = UILongPressGestureRecognizer(target: self, action: #selector(touched))
            touch.minimumPressDuration = 0
            touch.cancelsTouchesInView = false
            touch.delaysTouchesBegan = false
            touch.delaysTouchesEnded = false
            touch.delegate = self
            web.addGestureRecognizer(touch)

            let names: [Notification.Name] = [.atharAudioStarted, .atharSleepTimerFired]
            observers = names.map { name in
                NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                    self?.pauseVideo()
                }
            }
        }

        private func pauseVideo() {
            web?.evaluateJavaScript(Self.pauseScript, completionHandler: nil)
        }

        @objc private func touched(_ recognizer: UIGestureRecognizer) {
            if recognizer.state == .began { gate.engaged = true }
        }

        func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == Self.errorChannel else { return }
            let report = onUnavailable
            DispatchQueue.main.async { report() }
        }

        func gestureRecognizer(_ recognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        func detach() {
            for o in observers { NotificationCenter.default.removeObserver(o) }
            observers = []
            // المتحكّم يمسك معالج الرسائل بقوّة: يُفكّ هنا فلا يبقى المنسّق حيًّا بعد المشغّل.
            web?.configuration.userContentController.removeScriptMessageHandler(forName: Self.errorChannel)
            onUnavailable = {}
            web = nil
        }
    }
}

// MARK: - بطاقة الإذاعة

private struct LiveRadioCard: View {
    @EnvironmentObject private var store: AtharStore
    let source: LiveSource
    var tint: Color
    var live: Color
    @ObservedObject private var radio = RadioPlayer.shared

    private var isThisSource: Bool { radio.source?.id == source.id }
    private var playing: Bool { isThisSource && radio.isPlaying }

    var body: some View {
        AtharCard(padding: 16, elevation: .e2, tint: tint) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 12) {
                    IconChip(icon: "radio.fill", tint: tint, size: .lg)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(source.title)
                            .font(Theme.display(17, weight: .semibold))
                            .foregroundStyle(Theme.ink)
                        Text(source.subtitle)
                            .font(Theme.display(12))
                            .foregroundStyle(Theme.inkSoft)
                    }
                    Spacer(minLength: 6)
                    LivePill(color: live)
                }

                playButton

                if isThisSource, radio.isBuffering {
                    HStack(spacing: 8) {
                        ProgressView().controlSize(.small).tint(tint)
                        Text(loc("جارٍ الاتصال…"))
                    }
                    .font(Theme.display(12))
                    .foregroundStyle(Theme.inkSoft)
                    .frame(maxWidth: .infinity)
                }
                if isThisSource, let err = radio.error {
                    Text(err)
                        .font(Theme.display(12))
                        .foregroundStyle(Theme.danger)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if isThisSource {
                    // الإنهاء بيد المستخدم لا بمغادرة الشاشة: البثّ يستمرّ في الخلفية كالتلاوة.
                    Button {
                        Haptics.tap(enabled: store.hapticsEnabled)
                        radio.stop()
                    } label: {
                        Label(loc("إنهاء البثّ"), systemImage: "stop.fill")
                            .font(Theme.display(13, weight: .medium))
                            .foregroundStyle(Theme.inkSoft)
                            .frame(maxWidth: .infinity)
                    }
                    .pressable()
                }

                Text(loc("يُبثّ عبر الإنترنت ويستمرّ في الخلفية وعلى شاشة القفل حتى تُنهيه."))
                    .font(Theme.display(11))
                    .foregroundStyle(Theme.inkFaint)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity)
        }
    }

    @ViewBuilder
    private var playButton: some View {
        let label = Label(playing ? loc("إيقاف مؤقّت") : loc("تشغيل"),
                          systemImage: playing ? "pause.fill" : "play.fill")
            .font(Theme.display(17, weight: .semibold))
        Button {
            Haptics.tap(enabled: store.hapticsEnabled)
            if playing { radio.pause() } else if isThisSource { radio.resume() } else { radio.play(source) }
        } label: {
            if playing {
                label.gradientButton(LinearGradient(colors: [tint, tint.opacity(0.82)],
                                                    startPoint: .topLeading, endPoint: .bottomTrailing),
                                     glow: tint)
            } else {
                label.softButton(tint)
            }
        }
        .pressable()
        .animation(Motion.snappy, value: playing)
    }
}
