import SwiftUI
import UIKit

/// تقليبٌ كتقليب الورق: الصفحة تُرفع من طرفها وتنثني نحو كعب المصحف ثم تستقرّ، بظلّها
/// وانثنائها — `UIPageViewController` بأسلوب `pageCurl`، وهو ما لا يرسمه SwiftUI.
///
/// اتجاه المصحف العربي: الكعب يمينًا، والتالية تحت الحالية فتُرفع الحالية من حافّتها
/// اليسرى وتنقلب نحو اليمين.
/// - الصفحة المفردة: الكعب على الحافّة اليمنى (`.max`)، والترتيب طبيعي (التالية «بعد»).
/// - العَرضة: كعبٌ في الوسط (`.mid`) والوترية يمينًا. في الكعب الأوسط تقلّب UIKit
///   «إلى الأمام» الصفحةَ اليمنى نحو اليسار (كتابٌ لاتيني)، فيُعكس الترتيب: «بعد» =
///   الأسبق في المصحف. فيصير قلبُ اليسرى نحو اليمين — حركةُ «الوراء» عند UIKit —
///   هو التقدّم في القراءة، كما يُقلَّب المصحف المطبوع.
struct MushafCurlPager: UIViewControllerRepresentable {
    let startPage: Int
    let spread: Bool
    /// صفحةٌ طُلب الانتقال إليها — يفرّغها الأب بعد أن تُبلَّغ.
    let jumpTo: Int?
    let page: (Int) -> AnyView
    /// لون الورق: ظهرُ الورقة المقلوبة ورقٌ سادة بلونه، لا صورةُ وجهها معكوسةً شفّافة.
    var paper: Color = .clear
    /// يُبلَّغ بأولى صفحتي ما استقرّ على الشاشة (الوترية في العَرضة).
    let onSettle: (Int) -> Void
    let onJumpHandled: () -> Void

    @Environment(\.layoutDirection) private var layoutDirection

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIViewController(context: Context) -> CurlController {
        let spine: UIPageViewController.SpineLocation = spread ? .mid : .max
        let pvc = CurlController(transitionStyle: .pageCurl,
                                 navigationOrientation: .horizontal,
                                 options: [.spineLocation: NSNumber(value: spine.rawValue)])
        pvc.coordinatorRef = context.coordinator
        // ذو وجهين دائمًا: في الصفحة المفردة يكون لكل ورقةٍ ظهرٌ سادة (`BackHost`). كانت
        // UIKit بلا ظهرٍ ترسم وجه الورقة المنثنية معكوسًا شبهَ شفّاف، فتختلط سطوره
        // بسطور الصفحة التي تنكشف تحتها أثناء التقليب.
        pvc.isDoubleSided = true
        pvc.dataSource = context.coordinator
        pvc.delegate = context.coordinator
        pvc.view.backgroundColor = .clear
        // نقرةُ حافّة الصفحة تقلبها في `pageCurl`، والحافّة فيها آياتٌ تُنقر لخياراتها —
        // فالتقليب بالسحب وحده كما في القلّاب السابق.
        for g in pvc.gestureRecognizers where g is UITapGestureRecognizer { g.isEnabled = false }
        context.coordinator.show(first: Self.leaf(of: startPage, spread: spread), in: pvc, animated: false)
        let first = Self.leaf(of: startPage, spread: spread)
        DispatchQueue.main.async { onSettle(first) }
        return pvc
    }

    func updateUIViewController(_ pvc: CurlController, context: Context) {
        let c = context.coordinator
        c.parent = self
        // ما تغيّر في الأب (آيةٌ نُقرت، تلاوةٌ تجري، لونُ الصفحة…) يُعاد رسمه في
        // الصفحات الظاهرة؛ وما يُبنى لاحقًا يُبنى من `parent` الجديد أصلًا.
        for case let host as Coordinator.PageHost in pvc.viewControllers ?? [] {
            host.rootView = c.content(host.page)
        }
        if let target = jumpTo {
            let first = Self.leaf(of: target, spread: spread)
            if first != c.shownFirst {
                c.show(first: first, in: pvc, animated: false)
                Coordinator.announce(first)
            }
            DispatchQueue.main.async {
                onJumpHandled()
                onSettle(first)
            }
        }
    }

    /// يُعاد بناؤه كلّه إذا تبدّل قياسه (انظر `.id` في `MushafPager`) — فلا يُدار وفيه ورقةٌ عالقة.
    final class CurlController: UIPageViewController {
        weak var coordinatorRef: Coordinator?
    }

    /// أولى صفحتَي العَرضة التي تقع فيها الصفحة — وهي نفسها في الصفحة المفردة.
    static func leaf(of page: Int, spread: Bool) -> Int {
        let p = max(1, min(Quran.pageCount, page))
        guard spread else { return p }
        return p.isMultiple(of: 2) ? max(1, p - 1) : p
    }

    final class Coordinator: NSObject, UIPageViewControllerDataSource, UIPageViewControllerDelegate {
        var parent: MushafCurlPager
        private(set) var shownFirst = 0

        init(_ parent: MushafCurlPager) { self.parent = parent }

        final class PageHost: UIHostingController<AnyView> {
            let page: Int
            init(page: Int, root: AnyView) {
                self.page = page
                super.init(rootView: root)
                // لون الورقة يرسمه المحتوى نفسه (`.background` في القلّاب) فيتبع سِمة الصفحة.
                view.backgroundColor = .clear
            }
            @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }

            override func viewDidLoad() {
                super.viewDidLoad()
                // كل ورقةٍ بقياس القلّاب نفسه بلا هامش آمن: المتحكّم المضيف كان يحسب
                // هامش الشاشة السفلي للورقة الظاهرة وحدها (المنصوبة في النافذة)، والورقة
                // التي تُبنى تحت الانثناء لم تُنصب بعد فتُرسم بلا هامش — أطول بأربعٍ
                // وثلاثين نقطة، فتنزل سطورها ورقمها عن سطور أختها ثم تقفز حين تستقرّ.
                // ما يُحجز أسفل الصفحة يأتي صريحًا من القارئ (`bottomInset`).
                safeAreaRegions = []
            }
        }

        /// ظهر الورقة في الصفحة المفردة: ورقٌ سادة بلون الصفحة.
        final class BackHost: UIViewController {
            let page: Int
            init(page: Int, paper: Color) {
                self.page = page
                super.init(nibName: nil, bundle: nil)
                view.backgroundColor = UIColor(paper)
                view.isAccessibilityElement = false
            }
            @available(*, unavailable) required init?(coder: NSCoder) { fatalError() }
        }

        func content(_ page: Int) -> AnyView {
            AnyView(parent.page(page)
                .environmentObject(AtharStore.shared)
                .environment(\.layoutDirection, parent.layoutDirection)
                .environment(\.mushafPageLabeled, true)
                // كل ورقة حاوية مسمّاة للقارئ الصوتي: «سورة X، صفحة N، الجزء M»، وآياتها داخلها.
                .accessibilityElement(children: .contain)
                .accessibilityLabel(MadinahPageView.accessibilityLabel(page: page)))
        }

        /// يُعلن للقارئ الصوتي الصفحة التي استقرّ عليها التقليب.
        static func announce(_ first: Int) {
            guard UIAccessibility.isVoiceOverRunning else { return }
            UIAccessibility.post(notification: .pageScrolled,
                                 argument: MadinahPageView.accessibilityLabel(page: first))
        }

        private func host(_ page: Int) -> PageHost { PageHost(page: page, root: content(page)) }

        /// ما يُعرض لصفحةٍ أولى: صفحتها وحدها، أو العَرضة (الشفعية يسارًا والوترية يمينًا).
        private func controllers(first: Int) -> [UIViewController] {
            // الكعب الطرفيّ يقبل وجهًا واحدًا وإن كانت الأوراق ذات وجهين؛ والظهر يُطلب من المصدر.
            guard parent.spread else { return [host(first)] }
            let facing = min(Quran.pageCount, first + 1)
            return [host(facing), host(first)]
        }

        func show(first: Int, in pvc: UIPageViewController, animated: Bool) {
            shownFirst = first
            pvc.setViewControllers(controllers(first: first), direction: .forward, animated: animated)
        }

        // MARK: مصدر الصفحات
        //
        // يطلب UIKit الصفحات بترتيبٍ يساريّ: «بعد» صفحةٍ في عينه هي الأسبق في المصحف،
        // فيُقلَب الورق كما في المصحف: تُسحب الحافة اليسرى إلى اليمين لتظهر التالية.

        //
        // في الصفحة المفردة الأوراق ذات وجهين: الترتيب عند UIKit وجهٌ ثم ظهره ثم الوجه
        // التالي — فبعد الوجه ظهرُه، وبعد الظهر وجهُ ما يليه؛ وقبل الوجه ظهرُ ما سبقه.

        func pageViewController(_ pvc: UIPageViewController,
                                viewControllerAfter vc: UIViewController) -> UIViewController? {
            if !parent.spread, let front = vc as? PageHost {
                guard (1...Quran.pageCount).contains(front.page - 1) else { return nil }
                return BackHost(page: front.page, paper: parent.paper)
            }
            guard let p = (vc as? PageHost)?.page ?? (vc as? BackHost)?.page else { return nil }
            let next = p - 1
            return (1...Quran.pageCount).contains(next) ? host(next) : nil
        }

        func pageViewController(_ pvc: UIPageViewController,
                                viewControllerBefore vc: UIViewController) -> UIViewController? {
            if !parent.spread, let back = vc as? BackHost { return host(back.page) }
            guard let p = (vc as? PageHost)?.page else { return nil }
            let prev = p + 1
            guard (1...Quran.pageCount).contains(prev) else { return nil }
            return parent.spread ? host(prev) : BackHost(page: prev, paper: parent.paper)
        }

        func pageViewController(_ pvc: UIPageViewController, didFinishAnimating finished: Bool,
                                previousViewControllers: [UIViewController], transitionCompleted completed: Bool) {
            guard completed else { return }
            let pages = (pvc.viewControllers ?? []).compactMap { ($0 as? PageHost)?.page }
            guard let first = pages.min() else { return }
            let settled = MushafCurlPager.leaf(of: first, spread: parent.spread)
            guard settled != shownFirst else { return }
            shownFirst = settled
            parent.onSettle(settled)
            Self.announce(settled)
        }
    }
}
