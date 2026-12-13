import SwiftUI

/// اختيار ما يُضاف إلى الحفظ: سورة كاملة أو مدى آيات منها.
struct HifzPicker: View {
    let onAdd: ([AyahRef]) -> Void

    @EnvironmentObject private var store: AtharStore
    @Environment(\.dismiss) private var dismiss
    /// لا سورة مختارة عند الفتح: كان الافتراضي الخفيّ (الناس ١–٦) يجعل «أضِف» فعّالًا
    /// وصفّه خارج الشاشة، فتُضاف آيات لم يخترها أحد. الاختيار يبدأ مرئيًّا أو لا يبدأ.
    @State private var surahId: Int? = nil
    @State private var from = 1
    @State private var to = 6
    @State private var query = ""

    /// لون القسم للخلفية الزخرفية ولعلامة الاختيار — كجلسة الحفظ.
    private var sea: Color { Theme.accent(for: AppTab.hifz.accentKey) }
    private var ink: Color { Theme.iconTint(sea) }

    private var surah: Surah? { surahId.flatMap { Quran.surah($0) } }
    private var count: Int { max(0, to - from + 1) }

    private var filtered: [Surah] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return Quran.surahs }
        let n = q.searchKey
        return Quran.surahs.filter { ArabicSearch.matchesSurahName($0.name, q) || String($0.id) == n }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AtharBackground(tint: sea)
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 16) {
                            SettingsGroupTitle(text: loc("السورة"), tint: sea)
                            // بلا فرعٍ للفراغ كانت البطاقة تُرسم خاليةً بحدٍّ شعري لا غير،
                            // فلا يدري الباحث أبَحثُه لم يطابق شيئًا أم أنّ الورقة تعطّلت.
                            if filtered.isEmpty {
                                QuranEmptyState(icon: "magnifyingglass", tint: sea,
                                                title: loc("لا توجد نتائج"),
                                                description: loc("جرّب كلمة أخرى"))
                                    .padding(.vertical, 30)
                            } else {
                            SettingsCard {
                                ForEach(Array(filtered.prefix(query.isEmpty ? 114 : 12).enumerated()), id: \.element.id) { i, s in
                                    Button {
                                        surahId = s.id
                                        from = 1
                                        to = min(s.ayahCount, 10)
                                    } label: {
                                        HStack(spacing: 12) {
                                            Image(systemName: surahId == s.id ? "checkmark.circle.fill" : "circle")
                                                .font(.system(size: Theme.scaled(17)))
                                                // الحلقة غير المختارة بلون الفاصل كانت تكاد تختفي على البطاقة؛ رمادي
                                                // أوضح يجعل الصفوف تُقرأ مجموعةً واحدة يُختار منها.
                                                .foregroundStyle(surahId == s.id ? ink : Theme.inkFaint.opacity(0.55))
                                            // الرقم في عمود ثابت بأرقام متساوية العرض، فلا يقفز اسم السورة سبع
                                            // نقاط حين يكسب الرقم خانة (٩ ← ١٠).
                                            HStack(spacing: 4) {
                                                // بلا نقطة: في السطر العربي كانت تقع قبل الرقم «.1».
                                                Text(verbatim: s.id.counterText)
                                                    .monospacedDigit()
                                                    .foregroundStyle(surahId == s.id ? ink : Theme.inkSoft)
                                                    .frame(width: 32, alignment: .trailing)
                                                Text(loc("سورة %1$@", s.name))
                                            }
                                            .font(Theme.display(15, weight: surahId == s.id ? .semibold : .regular))
                                            .foregroundStyle(Theme.ink)
                                            Spacer()
                                            Text(s.ayahCount.ayahCountText)
                                                .font(Theme.display(11)).foregroundStyle(Theme.inkFaint)
                                        }
                                        .padding(.horizontal, 14).padding(.vertical, 11)
                                        .frame(minHeight: 44)   // هدف لمس كافٍ للصفوف القصيرة
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                    .id(s.id)   // هدف ScrollViewReader
                                    .accessibilityAddTraits(surahId == s.id ? .isSelected : [])
                                    if i < filtered.prefix(query.isEmpty ? 114 : 12).count - 1 { SettingsDivider() }
                                }
                            }
                            }

                            if let s = surah {
                                SettingsGroupTitle(text: loc("النطاق"), tint: sea)
                                SettingsCard {
                                    stepperRow(loc("من الآية"), value: $from, range: 1...s.ayahCount)
                                    SettingsDivider()
                                    stepperRow(loc("إلى الآية"), value: $to, range: 1...s.ayahCount)
                                }

                                Text(count > 0 ? addLine(count) : loc("النطاق غير صحيح"))
                                    .font(Theme.display(12))
                                    .foregroundStyle(count > 0 ? Theme.inkSoft : Theme.danger)
                            }
                        }
                        .padding(.horizontal, 18)
                        .padding(.top, 6)
                        .padding(.bottom, 30)
                        .readableWidth(560)
                    }
                    .scrollIndicators(.hidden)
                    // العودة باختيار سابق أو مسح البحث يعيد بناء القائمة كاملة (١١٤ صفًّا)،
                    // فنُحضر الصفّ المختار إلى النظر بدل أن يبقى الاختيار خارج الشاشة.
                    .onAppear { scrollToSelection(proxy) }
                    .onChange(of: query) { _, q in if q.isEmpty { scrollToSelection(proxy) } }
                }
            }
            .searchable(text: $query, prompt: loc("ابحث عن سورة"))
            .navigationTitle(loc("ما تريد حفظه"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(loc("cancel")) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(loc("أضِف")) {
                        guard count > 0, let surahId else { return }
                        let refs = (from...to).map { AyahRef(surah: surahId, ayah: $0) }
                        onAdd(refs)
                        dismiss()
                    }
                    .disabled(surahId == nil || count <= 0)
                }
            }
        }
    }

    /// المدى المختار قد يكون آية أو آيتين، و`Int.ayahCountText` مبنيّ على عدد آيات
    /// السورة (٣ فأكثر)، فنُفرد ونُثنّي هنا مع مطابقة الفعل ونترك الجمع له.
    private func addLine(_ n: Int) -> String {
        switch n {
        case 1:  return "آية ستُضاف إلى الحفظ"
        case 2:  return "آيتان ستُضافان إلى الحفظ"
        default: return "\(n.ayahCountText) ستُضاف إلى الحفظ"
        }
    }

    private func scrollToSelection(_ proxy: ScrollViewProxy) {
        guard let surahId else { return }
        // بعد أن تُبنى القائمة الجديدة، لا في لحظة تغيّر النصّ نفسها.
        DispatchQueue.main.async { proxy.scrollTo(surahId, anchor: .center) }
    }

    private func stepperRow(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack {
            Text(title).font(Theme.display(15)).foregroundStyle(Theme.ink)
            Spacer()
            Stepper(value: value, in: range) {
                Text(value.wrappedValue.counterText)
                    .font(Theme.display(16, weight: .semibold))
                    .foregroundStyle(Theme.ink)
                    .monospacedDigit()
            }
            .labelsHidden()
            Text(value.wrappedValue.counterText)
                .font(Theme.display(16, weight: .semibold))
                .foregroundStyle(ink)
                .monospacedDigit()
                .frame(minWidth: 34)
        }
        .padding(.horizontal, 14).padding(.vertical, 10)
    }
}
