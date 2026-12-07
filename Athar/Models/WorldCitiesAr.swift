import Foundation

/// أسماءُ مدن العالم بالعربية — لمن وصل مدينةً لا يعرف جيوكودرُ Apple اسمَها العربي
/// فيُعيدها بلغة أهلها (شكوى صاحب التطبيق: «طلع لي اسمها بالتايلندي»).
///
/// المفتاحُ الاسمُ الإنجليزيّ مطبَّعًا (حروفٌ صغيرة بلا علامات)، والقيمةُ ما يكتبه
/// العربُ في السفر والأخبار. ليست قائمةَ كلِّ مدن الأرض: هي وجهاتُ السفر والإقامة
/// والدراسة التي يقصدها أهلُ العربية، وما غاب عنها سقط إلى اسم البلد بالعربية.
enum WorldCitiesAr {

    static func name(forEnglish english: String) -> String? {
        let key = normalize(english)
        if let hit = table[key] { return hit }
        // «Bangkok Metropolis»، «Phuket Province»، «City of London»: الزوائدُ تُسقَط.
        for affix in [" city", " province", " district", " metropolis", " municipality", " governorate", " county"]
        where key.hasSuffix(affix) {
            if let hit = table[String(key.dropLast(affix.count))] { return hit }
        }
        if key.hasPrefix("city of "), let hit = table[String(key.dropFirst(8))] { return hit }
        return nil
    }

    static func normalize(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en"))
            .replacingOccurrences(of: "-", with: " ")
            .replacingOccurrences(of: "'", with: "")
            .replacingOccurrences(of: "’", with: "")
            .trimmingCharacters(in: .whitespaces)
            .lowercased()
    }

    private static let table: [String: String] = [
        // تايلند
        "bangkok": "بانكوك", "krung thep maha nakhon": "بانكوك", "phuket": "بوكيت", "pattaya": "باتايا",
        "chiang mai": "شيانغ ماي", "chiang rai": "شيانغ راي", "krabi": "كرابي", "ko samui": "كوه ساموي",
        "koh samui": "كوه ساموي", "hua hin": "هوا هين", "ayutthaya": "أيوتايا", "khao lak": "خاو لاك",
        "hat yai": "هات ياي", "nonthaburi": "نونتابوري", "surat thani": "سورات ثاني",
        // ماليزيا وسنغافورة وإندونيسيا وبروناي
        "kuala lumpur": "كوالالمبور", "putrajaya": "بوتراجايا", "george town": "جورج تاون", "penang": "بينانغ",
        "langkawi": "لنكاوي", "johor bahru": "جوهور بهرو", "malacca": "ملقا", "melaka": "ملقا",
        "kota kinabalu": "كوتا كينابالو", "ipoh": "إيبوه", "shah alam": "شاه علم", "petaling jaya": "بيتالينغ جايا",
        "genting highlands": "مرتفعات جنتنغ", "cameron highlands": "مرتفعات كاميرون", "singapore": "سنغافورة",
        "jakarta": "جاكرتا", "bandung": "باندونغ", "surabaya": "سورابايا", "denpasar": "دنباسار", "bali": "بالي",
        "ubud": "أوبود", "yogyakarta": "يوغياكارتا", "medan": "ميدان", "bogor": "بوغور", "puncak": "بونشاك",
        "lombok": "لومبوك", "bandar seri begawan": "بندر سري بكاوان",
        // شرق آسيا
        "tokyo": "طوكيو", "osaka": "أوساكا", "kyoto": "كيوتو", "yokohama": "يوكوهاما", "seoul": "سيول",
        "busan": "بوسان", "beijing": "بكين", "shanghai": "شنغهاي", "guangzhou": "غوانزو", "shenzhen": "شنجن",
        "hong kong": "هونغ كونغ", "macau": "ماكاو", "taipei": "تايبيه", "manila": "مانيلا", "cebu": "سيبو",
        "hanoi": "هانوي", "ho chi minh city": "هو تشي منه", "da nang": "دا نانغ", "phnom penh": "بنوم بنه",
        "yiwu": "ييوو", "hangzhou": "هانغتشو", "chengdu": "تشنغدو", "xian": "شيآن",
        // جنوب آسيا
        "new delhi": "نيودلهي", "delhi": "دلهي", "mumbai": "مومباي", "bengaluru": "بنغالور", "bangalore": "بنغالور",
        "hyderabad": "حيدر آباد", "chennai": "تشيناي", "kolkata": "كولكاتا", "kochi": "كوتشي", "lucknow": "لكناو",
        "karachi": "كراتشي", "lahore": "لاهور", "islamabad": "إسلام آباد", "rawalpindi": "راولبندي",
        "peshawar": "بيشاور", "faisalabad": "فيصل آباد", "multan": "ملتان", "dhaka": "دكا", "chittagong": "شيتاغونغ",
        "colombo": "كولومبو", "kandy": "كاندي", "male": "ماليه", "kathmandu": "كاتماندو", "kabul": "كابل",
        // آسيا الوسطى والقوقاز
        "tashkent": "طشقند", "samarkand": "سمرقند", "bukhara": "بخارى", "almaty": "ألماتي", "astana": "أستانا",
        "bishkek": "بيشكك", "dushanbe": "دوشنبه", "ashgabat": "عشق آباد", "baku": "باكو", "gabala": "قبالا",
        "qabala": "قبالا", "sheki": "شكي", "tbilisi": "تبليسي", "batumi": "باتومي", "kutaisi": "كوتايسي",
        "yerevan": "يريفان", "grozny": "غروزني", "kazan": "قازان", "moscow": "موسكو",
        "saint petersburg": "سانت بطرسبرغ", "sochi": "سوتشي",
        // تركيا
        "istanbul": "إسطنبول", "ankara": "أنقرة", "izmir": "إزمير", "antalya": "أنطاليا", "bursa": "بورصة",
        "trabzon": "طرابزون", "rize": "ريزا", "konya": "قونية", "bodrum": "بودروم", "fethiye": "فتحية",
        "marmaris": "مرمريس", "alanya": "ألانيا", "sapanca": "سبانجا", "yalova": "يلوا", "gaziantep": "غازي عنتاب",
        "adana": "أضنة", "kayseri": "قيصري", "sanliurfa": "شانلي أورفا", "mersin": "مرسين", "eskisehir": "إسكي شهير",
        "uzungol": "أوزنغول", "ayder": "آيدر", "cappadocia": "كابادوكيا", "nevsehir": "نوشهر",
        // إيران
        "tehran": "طهران", "mashhad": "مشهد", "isfahan": "أصفهان", "shiraz": "شيراز", "tabriz": "تبريز", "qom": "قم",
        // أوروبا الغربية
        "london": "لندن", "manchester": "مانشستر", "birmingham": "برمنغهام", "liverpool": "ليفربول",
        "leeds": "ليدز", "edinburgh": "إدنبرة", "glasgow": "غلاسكو", "cardiff": "كارديف", "oxford": "أكسفورد",
        "cambridge": "كامبريدج", "sheffield": "شيفيلد", "newcastle upon tyne": "نيوكاسل", "bristol": "بريستول",
        "nottingham": "نوتنغهام", "dublin": "دبلن", "paris": "باريس", "nice": "نيس", "lyon": "ليون",
        "marseille": "مرسيليا", "cannes": "كان", "toulouse": "تولوز", "strasbourg": "ستراسبورغ",
        "bordeaux": "بوردو", "brussels": "بروكسل", "antwerp": "أنتويرب", "amsterdam": "أمستردام",
        "rotterdam": "روتردام", "the hague": "لاهاي", "luxembourg": "لوكسمبورغ", "berlin": "برلين",
        "munich": "ميونخ", "frankfurt": "فرانكفورت", "frankfurt am main": "فرانكفورت", "hamburg": "هامبورغ",
        "cologne": "كولونيا", "dusseldorf": "دوسلدورف", "stuttgart": "شتوتغارت", "bonn": "بون",
        "aachen": "آخن", "garmisch partenkirchen": "غارمش", "vienna": "فيينا", "salzburg": "سالزبورغ",
        "innsbruck": "إنسبروك", "zell am see": "زيلامسي", "kaprun": "كابرون", "zurich": "زيورخ",
        "geneva": "جنيف", "bern": "برن", "lucerne": "لوسيرن", "interlaken": "إنترلاكن", "lausanne": "لوزان",
        "montreux": "مونترو", "basel": "بازل", "zermatt": "زيرمات", "grindelwald": "غريندلفالد",
        "rome": "روما", "milan": "ميلانو", "venice": "البندقية", "florence": "فلورنسا", "naples": "نابولي",
        "turin": "تورينو", "bologna": "بولونيا", "madrid": "مدريد", "barcelona": "برشلونة", "seville": "إشبيلية",
        "granada": "غرناطة", "cordoba": "قرطبة", "malaga": "ملقة", "marbella": "ماربيا", "valencia": "بلنسية",
        "toledo": "طليطلة", "lisbon": "لشبونة", "porto": "بورتو", "athens": "أثينا", "thessaloniki": "سالونيك",
        "santorini": "سانتوريني", "mykonos": "ميكونوس", "valletta": "فاليتا", "monaco": "موناكو",
        // شمال وشرق أوروبا والبلقان
        "stockholm": "ستوكهولم", "gothenburg": "غوتنبرغ", "malmo": "مالمو", "oslo": "أوسلو", "bergen": "بيرغن",
        "copenhagen": "كوبنهاغن", "helsinki": "هلسنكي", "reykjavik": "ريكيافيك", "warsaw": "وارسو",
        "krakow": "كراكوف", "prague": "براغ", "budapest": "بودابست", "bratislava": "براتيسلافا",
        "bucharest": "بوخارست", "sofia": "صوفيا", "belgrade": "بلغراد", "zagreb": "زغرب", "dubrovnik": "دوبروفنيك",
        "ljubljana": "ليوبليانا", "sarajevo": "سراييفو", "mostar": "موستار", "travnik": "ترافنيك",
        "bihac": "بيهاتش", "tirana": "تيرانا", "pristina": "بريشتينا", "skopje": "سكوبيه",
        "podgorica": "بودغوريتسا", "kyiv": "كييف", "kiev": "كييف", "minsk": "مينسك", "riga": "ريغا",
        "vilnius": "فيلنيوس", "tallinn": "تالين", "chisinau": "كيشيناو", "nicosia": "نيقوسيا",
        "larnaca": "لارنكا", "limassol": "ليماسول", "paphos": "بافوس",
        // أمريكا الشمالية
        "new york": "نيويورك", "washington": "واشنطن", "los angeles": "لوس أنجلوس", "san francisco": "سان فرانسيسكو",
        "san diego": "سان دييغو", "san jose": "سان خوسيه", "chicago": "شيكاغو", "houston": "هيوستن",
        "dallas": "دالاس", "austin": "أوستن", "miami": "ميامي", "orlando": "أورلاندو", "tampa": "تامبا",
        "boston": "بوسطن", "philadelphia": "فيلادلفيا", "atlanta": "أتلانتا", "detroit": "ديترويت",
        "dearborn": "ديربورن", "seattle": "سياتل", "portland": "بورتلاند", "denver": "دنفر", "phoenix": "فينيكس",
        "las vegas": "لاس فيغاس", "minneapolis": "مينيابوليس", "columbus": "كولومبوس", "pittsburgh": "بيتسبرغ",
        "cleveland": "كليفلاند", "nashville": "ناشفيل", "indianapolis": "إنديانابوليس", "kansas city": "كانساس سيتي",
        "st. louis": "سانت لويس", "saint louis": "سانت لويس", "new orleans": "نيو أورلينز",
        "salt lake city": "سولت ليك سيتي", "honolulu": "هونولولو", "toronto": "تورنتو", "montreal": "مونتريال",
        "vancouver": "فانكوفر", "ottawa": "أوتاوا", "calgary": "كالغاري", "edmonton": "إدمونتون",
        "winnipeg": "وينيبيغ", "halifax": "هاليفاكس", "mississauga": "ميسيساغا", "mexico city": "مكسيكو سيتي",
        "cancun": "كانكون", "havana": "هافانا",
        // أمريكا الجنوبية
        "sao paulo": "ساو باولو", "rio de janeiro": "ريو دي جانيرو", "brasilia": "برازيليا",
        "buenos aires": "بوينس آيرس", "santiago": "سانتياغو", "lima": "ليما", "bogota": "بوغوتا", "caracas": "كاراكاس",
        // أفريقيا (غير العربية)
        "lagos": "لاغوس", "abuja": "أبوجا", "kano": "كانو", "accra": "أكرا", "dakar": "داكار", "bamako": "باماكو",
        "niamey": "نيامي", "ndjamena": "نجامينا", "addis ababa": "أديس أبابا", "nairobi": "نيروبي",
        "mombasa": "مومباسا", "kampala": "كمبالا", "dar es salaam": "دار السلام", "zanzibar": "زنجبار",
        "kigali": "كيغالي", "johannesburg": "جوهانسبرغ", "cape town": "كيب تاون", "durban": "ديربان",
        "pretoria": "بريتوريا", "port louis": "بورت لويس", "victoria": "فيكتوريا",
        // أستراليا ونيوزيلندا
        "sydney": "سيدني", "melbourne": "ملبورن", "brisbane": "بريزبن", "perth": "بيرث", "adelaide": "أديلايد",
        "canberra": "كانبرا", "gold coast": "غولد كوست", "auckland": "أوكلاند", "wellington": "ويلنغتون",
        "christchurch": "كرايستشيرش", "queenstown": "كوينزتاون",
    ]
}
