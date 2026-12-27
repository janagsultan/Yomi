import SwiftUI
import UserNotifications
import AlarmKit
import Charts
import HealthKit

// MARK: - Features.swift

var cal: Calendar { var c = Calendar(identifier: .gregorian); c.timeZone = cairo; return c }
func dayKey(_ d: Date) -> String {
    let c = cal.dateComponents([.year, .month, .day], from: d)
    return "\(c.year!)-\(c.month!)-\(c.day!)"
}
func at(_ day: Date, _ hour: Int, _ minute: Int = 0) -> Date {
    cal.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
}

// Asr (standard shadow rule) and Maghrib (sunset)
func afternoonTimes(_ day: Date) -> (asr: Date, maghrib: Date) {
    var utc = cal; utc.timeZone = TimeZone(identifier: "UTC")!
    let midnight = utc.date(from: cal.dateComponents([.year, .month, .day], from: day))!
    let rad = Double.pi / 180
    let d = midnight.timeIntervalSince1970 / 86400 + 2440588 - 2451545 + 0.5
    let g = (357.529 + 0.98560028 * d) * rad
    let q = (280.459 + 0.98564736 * d).truncatingRemainder(dividingBy: 360)
    let L = (q + 1.915 * sin(g) + 0.020 * sin(2 * g)) * rad
    let e = (23.439 - 0.00000036 * d) * rad
    let decl = asin(sin(e) * sin(L))
    var eqt = (q / 15 - atan2(cos(e) * sin(L), cos(L)) / rad / 15).truncatingRemainder(dividingBy: 24)
    if eqt > 12 { eqt -= 24 }
    if eqt < -12 { eqt += 24 }
    let noon = 12 - longitude / 15 - eqt
    func time(_ altitude: Double) -> Date {
        let x = (sin(altitude) - sin(decl) * sin(latitude * rad)) / (cos(decl) * cos(latitude * rad))
        return midnight.addingTimeInterval((noon + acos(x) / rad / 15) * 3600)
    }
    return (time(atan(1 / (1 + tan(abs(latitude * rad - decl))))), time(-0.833 * rad))
}

// MARK: - Saved data (new keys only)
struct Affirmation: Codable, Identifiable { var id = UUID(); var text = ""; var time = Date() }
struct Food: Codable, Identifiable {
    var id = UUID(); var date = Date(); var name = ""
    var kcal = 0.0, protein = 0.0, carbs = 0.0, fat = 0.0
}
struct Settings: Codable {
    var fasting = false
    var waterEvery = 45
    var waterEndHour = 12
    var usualWake = at(Date(), 7)
    var tasbiha = "سبحان الله"
    var tasbihaTime = at(Date(), 17)
    var tasbihaOn = false
    var affirmations: [Affirmation] = []
    var foods: [Food] = []
    var counts: [String: Int] = [:]
}

@Observable final class Store {
    var s: Settings {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(s), forKey: "features.v1") }
    }
    init() {
        let data = UserDefaults.standard.data(forKey: "features.v1")
        s = data.flatMap { try? JSONDecoder().decode(Settings.self, from: $0) } ?? Settings()
    }
}

// MARK: - Azkar 
struct Zikr { let text: String; let count: Int }
let morningAzkar = [
    Zikr(text: "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ", count: 1),
    Zikr(text: "قُلْ هُوَ اللَّهُ أَحَدٌ، اللَّهُ الصَّمَدُ، لَمْ يَلِدْ وَلَمْ يُولَدْ، وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ", count: 3),
    Zikr(text: "قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ، مِنْ شَرِّ مَا خَلَقَ، وَمِنْ شَرِّ غَاسِقٍ إِذَا وَقَبَ، وَمِنْ شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ، وَمِنْ شَرِّ حَاسِدٍ إِذَا حَسَدَ", count: 3),
    Zikr(text: "قُلْ أَعُوذُ بِرَبِّ النَّاسِ، مَلِكِ النَّاسِ، إِلَٰهِ النَّاسِ، مِنْ شَرِّ الْوَسْوَاسِ الْخَنَّاسِ، الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ، مِنَ الْجِنَّةِ وَالنَّاسِ", count: 3),
    Zikr(text: "أصبحنا وأصبح الملك لله، والحمد لله، لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير. رب أسألك خير ما في هذا اليوم وخير ما بعده، وأعوذ بك من شر ما في هذا اليوم وشر ما بعده. رب أعوذ بك من الكسل وسوء الكبر، رب أعوذ بك من عذاب في النار وعذاب في القبر", count: 1),
    Zikr(text: "اللهم أنت ربي لا إله إلا أنت، خلقتني وأنا عبدك، وأنا على عهدك ووعدك ما استطعت، أعوذ بك من شر ما صنعت، أبوء لك بنعمتك علي وأبوء بذنبي، فاغفر لي فإنه لا يغفر الذنوب إلا أنت", count: 1),
    Zikr(text: "رضيت بالله ربًا، وبالإسلام دينًا، وبمحمد صلى الله عليه وسلم نبيًا", count: 3),
    Zikr(text: "اللهم إني أصبحت أشهدك، وأشهد حملة عرشك وملائكتك وجميع خلقك، أنك أنت الله لا إله إلا أنت وحدك لا شريك لك، وأن محمدًا عبدك ورسولك", count: 4),
    Zikr(text: "اللهم ما أصبح بي من نعمة أو بأحد من خلقك فمنك وحدك لا شريك لك، فلك الحمد ولك الشكر", count: 1),
    Zikr(text: "حسبي الله لا إله إلا هو، عليه توكلت وهو رب العرش العظيم", count: 7),
    Zikr(text: "بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء وهو السميع العليم", count: 3),
    Zikr(text: "اللهم بك أصبحنا وبك أمسينا، وبك نحيا وبك نموت وإليك النشور", count: 1),
    Zikr(text: "أصبحنا على فطرة الإسلام، وعلى كلمة الإخلاص، وعلى دين نبينا محمد صلى الله عليه وسلم، وعلى ملة أبينا إبراهيم حنيفًا مسلمًا وما كان من المشركين", count: 1),
    Zikr(text: "سبحان الله وبحمده، عدد خلقه، ورضا نفسه، وزنة عرشه، ومداد كلماته", count: 3),
    Zikr(text: "اللهم عافني في بدني، اللهم عافني في سمعي، اللهم عافني في بصري، لا إله إلا أنت. اللهم إني أعوذ بك من الكفر والفقر، وأعوذ بك من عذاب القبر، لا إله إلا أنت", count: 3),
    Zikr(text: "اللهم إني أسألك العفو والعافية في الدنيا والآخرة، اللهم إني أسألك العفو والعافية في ديني ودنياي وأهلي ومالي، اللهم استر عوراتي وآمن روعاتي، اللهم احفظني من بين يدي ومن خلفي وعن يميني وعن شمالي ومن فوقي، وأعوذ بعظمتك أن أغتال من تحتي", count: 1),
    Zikr(text: "يا حي يا قيوم برحمتك أستغيث، أصلح لي شأني كله، ولا تكلني إلى نفسي طرفة عين", count: 3),
    Zikr(text: "أصبحنا وأصبح الملك لله رب العالمين، اللهم إني أسألك خير هذا اليوم: فتحه ونصره ونوره وبركته وهداه، وأعوذ بك من شر ما فيه وشر ما بعده", count: 1),
    Zikr(text: "اللهم عالم الغيب والشهادة، فاطر السماوات والأرض، رب كل شيء ومليكه، أشهد أن لا إله إلا أنت، أعوذ بك من شر نفسي ومن شر الشيطان وشركه، وأن أقترف على نفسي سوءًا أو أجره إلى مسلم", count: 1),
    Zikr(text: "أعوذ بكلمات الله التامات من شر ما خلق", count: 3),
    Zikr(text: "اللهم صل وسلم على نبينا محمد", count: 10),
    Zikr(text: "اللهم إنا نعوذ بك من أن نشرك بك شيئًا نعلمه، ونستغفرك لما لا نعلمه", count: 3),
    Zikr(text: "اللهم إني أعوذ بك من الهم والحزن، وأعوذ بك من العجز والكسل، وأعوذ بك من الجبن والبخل، وأعوذ بك من غلبة الدين وقهر الرجال", count: 3),
    Zikr(text: "أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه", count: 3),
    Zikr(text: "يا رب لك الحمد كما ينبغي لجلال وجهك وعظيم سلطانك", count: 3),
    Zikr(text: "اللهم إني أسألك علمًا نافعًا، ورزقًا طيبًا، وعملًا متقبلًا", count: 1),
    Zikr(text: "اللهم أنت ربي لا إله إلا أنت، عليك توكلت وأنت رب العرش العظيم، ما شاء الله كان وما لم يشأ لم يكن، ولا حول ولا قوة إلا بالله العلي العظيم، أعلم أن الله على كل شيء قدير، وأن الله قد أحاط بكل شيء علمًا", count: 1),
    Zikr(text: "لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير", count: 100)
]
let nightAzkar = [
    Zikr(text: "اللَّهُ لَا إِلَٰهَ إِلَّا هُوَ الْحَيُّ الْقَيُّومُ ۚ لَا تَأْخُذُهُ سِنَةٌ وَلَا نَوْمٌ ۚ لَهُ مَا فِي السَّمَاوَاتِ وَمَا فِي الْأَرْضِ ۗ مَنْ ذَا الَّذِي يَشْفَعُ عِنْدَهُ إِلَّا بِإِذْنِهِ ۚ يَعْلَمُ مَا بَيْنَ أَيْدِيهِمْ وَمَا خَلْفَهُمْ ۖ وَلَا يُحِيطُونَ بِشَيْءٍ مِنْ عِلْمِهِ إِلَّا بِمَا شَاءَ ۚ وَسِعَ كُرْسِيُّهُ السَّمَاوَاتِ وَالْأَرْضَ ۖ وَلَا يَئُودُهُ حِفْظُهُمَا ۚ وَهُوَ الْعَلِيُّ الْعَظِيمُ", count: 1),
    Zikr(text: "آمَنَ الرَّسُولُ بِمَا أُنْزِلَ إِلَيْهِ مِنْ رَبِّهِ وَالْمُؤْمِنُونَ ۚ كُلٌّ آمَنَ بِاللَّهِ وَمَلَائِكَتِهِ وَكُتُبِهِ وَرُسُلِهِ لَا نُفَرِّقُ بَيْنَ أَحَدٍ مِنْ رُسُلِهِ ۚ وَقَالُوا سَمِعْنَا وَأَطَعْنَا ۖ غُفْرَانَكَ رَبَّنَا وَإِلَيْكَ الْمَصِيرُ. لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا ۚ لَهَا مَا كَسَبَتْ وَعَلَيْهَا مَا اكْتَسَبَتْ ۗ رَبَّنَا لَا تُؤَاخِذْنَا إِنْ نَسِينَا أَوْ أَخْطَأْنَا ۚ رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهُ عَلَى الَّذِينَ مِنْ قَبْلِنَا ۚ رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ ۖ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا ۚ أَنْتَ مَوْلَانَا فَانْصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ", count: 1),
    Zikr(text: "قُلْ هُوَ اللَّهُ أَحَدٌ، اللَّهُ الصَّمَدُ، لَمْ يَلِدْ وَلَمْ يُولَدْ، وَلَمْ يَكُنْ لَهُ كُفُوًا أَحَدٌ", count: 3),
    Zikr(text: "قُلْ أَعُوذُ بِرَبِّ الْفَلَقِ، مِنْ شَرِّ مَا خَلَقَ، وَمِنْ شَرِّ غَاسِقٍ إِذَا وَقَبَ، وَمِنْ شَرِّ النَّفَّاثَاتِ فِي الْعُقَدِ، وَمِنْ شَرِّ حَاسِدٍ إِذَا حَسَدَ", count: 3),
    Zikr(text: "قُلْ أَعُوذُ بِرَبِّ النَّاسِ، مَلِكِ النَّاسِ، إِلَٰهِ النَّاسِ، مِنْ شَرِّ الْوَسْوَاسِ الْخَنَّاسِ، الَّذِي يُوَسْوِسُ فِي صُدُورِ النَّاسِ، مِنَ الْجِنَّةِ وَالنَّاسِ", count: 3),
    Zikr(text: "أمسينا وأمسى الملك لله، والحمد لله، لا إله إلا الله وحده لا شريك له، له الملك وله الحمد وهو على كل شيء قدير. رب أسألك خير ما في هذه الليلة وخير ما بعدها، وأعوذ بك من شر ما في هذه الليلة وشر ما بعدها. رب أعوذ بك من الكسل وسوء الكبر، رب أعوذ بك من عذاب في النار وعذاب في القبر", count: 1),
    Zikr(text: "اللهم أنت ربي لا إله إلا أنت، خلقتني وأنا عبدك، وأنا على عهدك ووعدك ما استطعت، أعوذ بك من شر ما صنعت، أبوء لك بنعمتك علي وأبوء بذنبي، فاغفر لي فإنه لا يغفر الذنوب إلا أنت", count: 1),
    Zikr(text: "رضيت بالله ربًا، وبالإسلام دينًا، وبمحمد صلى الله عليه وسلم نبيًا", count: 3),
    Zikr(text: "اللهم إني أمسيت أشهدك، وأشهد حملة عرشك وملائكتك وجميع خلقك، أنك أنت الله لا إله إلا أنت وحدك لا شريك لك، وأن محمدًا عبدك ورسولك", count: 4),
    Zikr(text: "اللهم ما أمسى بي من نعمة أو بأحد من خلقك فمنك وحدك لا شريك لك، فلك الحمد ولك الشكر", count: 1),
    Zikr(text: "حسبي الله لا إله إلا هو، عليه توكلت وهو رب العرش العظيم", count: 7),
    Zikr(text: "بسم الله الذي لا يضر مع اسمه شيء في الأرض ولا في السماء وهو السميع العليم", count: 3),
    Zikr(text: "اللهم بك أمسينا وبك أصبحنا، وبك نحيا وبك نموت وإليك المصير", count: 1),
    Zikr(text: "أمسينا على فطرة الإسلام، وعلى كلمة الإخلاص، وعلى دين نبينا محمد صلى الله عليه وسلم، وعلى ملة أبينا إبراهيم حنيفًا مسلمًا وما كان من المشركين", count: 1),
    Zikr(text: "سبحان الله وبحمده، عدد خلقه، ورضا نفسه، وزنة عرشه، ومداد كلماته", count: 3),
    Zikr(text: "اللهم عافني في بدني، اللهم عافني في سمعي، اللهم عافني في بصري، لا إله إلا أنت. اللهم إني أعوذ بك من الكفر والفقر، وأعوذ بك من عذاب القبر، لا إله إلا أنت", count: 3),
    Zikr(text: "اللهم إني أسألك العفو والعافية في الدنيا والآخرة، اللهم إني أسألك العفو والعافية في ديني ودنياي وأهلي ومالي، اللهم استر عوراتي وآمن روعاتي، اللهم احفظني من بين يدي ومن خلفي وعن يميني وعن شمالي ومن فوقي، وأعوذ بعظمتك أن أغتال من تحتي", count: 1),
    Zikr(text: "يا حي يا قيوم برحمتك أستغيث، أصلح لي شأني كله، ولا تكلني إلى نفسي طرفة عين", count: 3),
    Zikr(text: "أمسينا وأمسى الملك لله رب العالمين، اللهم إني أسألك خير هذه الليلة: فتحها ونصرها ونورها وبركتها وهداها، وأعوذ بك من شر ما فيها وشر ما بعدها", count: 1),
    Zikr(text: "اللهم عالم الغيب والشهادة، فاطر السماوات والأرض، رب كل شيء ومليكه، أشهد أن لا إله إلا أنت، أعوذ بك من شر نفسي ومن شر الشيطان وشركه، وأن أقترف على نفسي سوءًا أو أجره إلى مسلم", count: 1),
    Zikr(text: "أعوذ بكلمات الله التامات من شر ما خلق", count: 3),
    Zikr(text: "اللهم صل وسلم على نبينا محمد", count: 10),
    Zikr(text: "اللهم إنا نعوذ بك من أن نشرك بك شيئًا نعلمه، ونستغفرك لما لا نعلمه", count: 3),
    Zikr(text: "اللهم إني أعوذ بك من الهم والحزن، وأعوذ بك من العجز والكسل، وأعوذ بك من الجبن والبخل، وأعوذ بك من غلبة الدين وقهر الرجال", count: 3),
    Zikr(text: "أستغفر الله العظيم الذي لا إله إلا هو الحي القيوم وأتوب إليه", count: 3),
    Zikr(text: "يا رب لك الحمد كما ينبغي لجلال وجهك وعظيم سلطانك", count: 3),
    Zikr(text: "اللهم أنت ربي لا إله إلا أنت، عليك توكلت وأنت رب العرش العظيم، ما شاء الله كان وما لم يشأ لم يكن، ولا حول ولا قوة إلا بالله العلي العظيم، أعلم أن الله على كل شيء قدير، وأن الله قد أحاط بكل شيء علمًا", count: 1)
]

// MARK: - Notifications
func wakeStart(_ day: Date, _ s: Settings) -> Date {
    // Remember the Fajr alarm time while it is still scheduled
    for alarm in (try? AlarmManager.shared.alarms) ?? [] {
        if case .fixed(let date)? = alarm.schedule {
            UserDefaults.standard.set(date.timeIntervalSince1970, forKey: "wakeTime")
        }
    }
    let saved = Date(timeIntervalSince1970: UserDefaults.standard.double(forKey: "wakeTime"))
    if cal.isDate(saved, inSameDayAs: day) { return saved }
    let c = cal.dateComponents([.hour, .minute], from: s.usualWake)
    return at(day, c.hour!, c.minute!).addingTimeInterval(1800)
}

func reschedule(_ s: Settings) async {
    let center = UNUserNotificationCenter.current()
    guard (try? await center.requestAuthorization(options: [.alert, .sound])) == true else { return }
    center.removeAllPendingNotificationRequests()   // delivered ones stay

    func add(_ id: String, _ title: String, _ body: String, _ date: Date, repeats: Bool = false) async {
        let content = UNMutableNotificationContent()
        content.title = title; content.body = body; content.sound = .default
        var parts = cal.dateComponents(repeats ? [.hour, .minute] : [.year, .month, .day, .hour, .minute], from: date)
        parts.timeZone = cairo
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: repeats)
        try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
    }

    // Daily repeating reminders (iOS keeps at most 64 pending in total)
    var used = 0
    for a in s.affirmations.prefix(10) where !a.text.isEmpty {
        await add("affirm-\(a.id)", "For you", a.text, a.time, repeats: true); used += 1
    }
    if s.tasbihaOn {
        await add("tasbiha", "Daily tasbiha", s.tasbiha, s.tasbihaTime, repeats: true); used += 1
    }

    var queue: [(id: String, title: String, body: String, date: Date)] = []
    for offset in 0...2 {
        let day = cal.date(byAdding: .day, value: offset, to: Date())!
        let key = dayKey(day)
        let start = wakeStart(day, s)
        let after = afternoonTimes(day)

        func spread(_ list: [Zikr], _ title: String, _ name: String, from: Date, to: Date) {
            guard to > from else { return }
            let gap = to.timeIntervalSince(from) / Double(list.count + 1)
            for (i, z) in list.enumerated() {
                queue.append(("\(name)-\(key)-\(i)", title, z.text, from.addingTimeInterval(gap * Double(i + 1))))
            }
        }
        spread(morningAzkar, "Morning azkar", "am", from: start, to: after.asr)
        spread(nightAzkar, "Night azkar", "pm", from: after.asr, to: at(day, 22))

        var water: [Date] = []
        let step = Double(max(s.waterEvery, 15) * 60)
        if s.fasting {
            water = Array(stride(from: after.maghrib, through: at(day, 23), by: step))
            water.append(sunTimes(for: day).fajr.addingTimeInterval(-2700))   // suhoor
        } else if start <= at(day, s.waterEndHour) {
            water = Array(stride(from: start, through: at(day, s.waterEndHour), by: step))
        }
        for (i, date) in water.enumerated() {
            queue.append(("water-\(key)-\(i)", "Water", "Time for a glass of water", date))
        }
    }
    let next = queue.filter { $0.date > Date() }.sorted { $0.date < $1.date }.prefix(64 - used)
    for n in next { await add(n.id, n.title, n.body, n.date) }
}

// MARK: - Screens
struct RootView: View {
    @State private var store = Store()
    @Environment(\.scenePhase) private var phase
    var body: some View {
        TabView {
            ContentView().tabItem { Label("Fajr", systemImage: "sunrise") }
            AzkarView(store: store).tabItem { Label("Azkar", systemImage: "book") }
            FoodView(store: store).tabItem { Label("Food", systemImage: "fork.knife") }
            ReminderView(store: store).tabItem { Label("Reminders", systemImage: "bell") }
            FitnessView().tabItem { Label("Fitness", systemImage: "dumbbell") }
        }
        .onChange(of: phase, initial: true) {
            let s = store.s
            Task { await reschedule(s) }
        }
    }
}

struct AzkarView: View {
    let store: Store
    var body: some View {
        NavigationStack {
            List {
                section("Morning", morningAzkar, "am")
                section("Night", nightAzkar, "pm")
            }
            .navigationTitle("Azkar")
        }
    }
    func section(_ title: String, _ list: [Zikr], _ name: String) -> some View {
        Section(title) {
            ForEach(list.indices, id: \.self) { i in
                let key = "\(name)-\(dayKey(Date()))-\(i)"
                let done = store.s.counts[key, default: 0]
                Button { if done < list[i].count { store.s.counts[key] = done + 1 } } label: {
                    VStack(alignment: .leading) {
                        Text(list[i].text).font(.title3).foregroundStyle(.primary)
                        Text(done == list[i].count ? "Done ✓" : "\(done) of \(list[i].count)")
                    }
                }
            }
        }
    }
}

struct FoodView: View {
    @Bindable var store: Store
    @State private var new = Food()
    var body: some View {
        let today = store.s.foods.filter { cal.isDateInToday($0.date) }
        let weekStart = cal.date(byAdding: .day, value: -6, to: cal.startOfDay(for: Date()))!
        let week = store.s.foods.filter { $0.date >= weekStart }
        let days = max(Set(week.map { dayKey($0.date) }).count, 1)
        let average = week.reduce(0) { $0 + $1.kcal } / Double(days)
        NavigationStack {
            Form {
                Section("Today") {
                    row("Calories", today.reduce(0) { $0 + $1.kcal }, "2,100–2,200 (aim 2,150)")
                    row("Protein g", today.reduce(0) { $0 + $1.protein }, "110–125 (105+ is a win)")
                    row("Carbs g", today.reduce(0) { $0 + $1.carbs }, "220–250 (aim 235)")
                    row("Fat g", today.reduce(0) { $0 + $1.fat }, "65–80 (aim 75)")
                }
                Section("Last 7 days, logged days only") {
                    Text("Average \(Int(average)) kcal")
                    if !week.isEmpty && abs(average - 2150) <= 100 { Text("On track ✓") }
                }
                Section("Add food") {
                    TextField("Name", text: $new.name)
                    field("Calories", $new.kcal)
                    field("Protein g", $new.protein)
                    field("Carbs g", $new.carbs)
                    field("Fat g", $new.fat)
                    Button("Add") { new.date = Date(); store.s.foods.append(new); new = Food() }
                        .disabled(new.name.isEmpty)
                }
                Section("Logged today (swipe to delete)") {
                    ForEach(today) { Text("\($0.name), \(Int($0.kcal)) kcal") }
                        .onDelete { set in
                            let ids = set.map { today[$0].id }
                            store.s.foods.removeAll { ids.contains($0.id) }
                        }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Food")
        }
    }
    func row(_ name: String, _ value: Double, _ goal: String) -> some View {
        LabeledContent(name) { Text("\(Int(value))  of  \(goal)") }
    }
    func field(_ name: String, _ value: Binding<Double>) -> some View {
        LabeledContent(name) {
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }
}

struct ReminderView: View {
    @Bindable var store: Store
    var body: some View {
        NavigationStack {
            Form {
                Section("Water") {
                    Toggle("Fasting day", isOn: $store.s.fasting)
                    Stepper("Every \(store.s.waterEvery) min", value: $store.s.waterEvery, in: 15...120, step: 15)
                    Stepper("Stop at \(store.s.waterEndHour):00", value: $store.s.waterEndHour, in: 9...23)
                    DatePicker("Usual wake-up", selection: $store.s.usualWake, displayedComponents: .hourAndMinute)
                }
                Section("Tasbiha") {
                    Toggle("Remind me", isOn: $store.s.tasbihaOn)
                    TextField("Tasbiha", text: $store.s.tasbiha)
                    DatePicker("Time", selection: $store.s.tasbihaTime, displayedComponents: .hourAndMinute)
                }
                Section("Affirmations (up to 10)") {
                    ForEach($store.s.affirmations) { $a in
                        VStack {
                            TextField("Your affirmation", text: $a.text)
                            DatePicker("Time", selection: $a.time, displayedComponents: .hourAndMinute)
                        }
                    }
                    .onDelete { store.s.affirmations.remove(atOffsets: $0) }
                    if store.s.affirmations.count < 10 {
                        Button("Add affirmation") { store.s.affirmations.append(Affirmation()) }
                    }
                }
            }
            .environment(\.timeZone, cairo)
            .navigationTitle("Reminders")
            .onDisappear { let s = store.s; Task { await reschedule(s) } }
        }
    }
}

// MARK: - Body.swift

// One tab holding Gym, Body and Health, so the tab bar stays at five
struct FitnessView: View {
    @State private var page = "Gym"
    var body: some View {
        VStack(spacing: 0) {
            Picker("Section", selection: $page) {
                ForEach(["Gym", "Body", "Health"], id: \.self) { Text($0) }
            }
            .pickerStyle(.segmented)
            .padding()
            switch page {
            case "Body": BodyView()
            case "Health": HealthView()
            default: GymView()
            }
        }
    }
}

struct Measure: Codable, Identifiable {
    var id = UUID(); var date = Date()
    var weight: Double?, waist: Double?, hips: Double?, thigh: Double?
}
struct BodyData: Codable {
    var entries: [Measure] = []
    var checklist: [String] = []
    var ticks: Set<String> = []
}

struct BodyView: View {
    @State private var data: BodyData = {
        let saved = UserDefaults.standard.data(forKey: "body.v1")
        return saved.flatMap { try? JSONDecoder().decode(BodyData.self, from: $0) } ?? BodyData()
    }()
    @State private var new = Measure()
    @State private var item = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Today's checklist (swipe to delete)") {
                    ForEach(data.checklist, id: \.self) { name in
                        let key = "\(dayKey(Date()))|\(name)"
                        Toggle(name, isOn: Binding(
                            get: { data.ticks.contains(key) },
                            set: { if $0 { data.ticks.insert(key) } else { data.ticks.remove(key) } }))
                    }
                    .onDelete { data.checklist.remove(atOffsets: $0) }
                    HStack {
                        TextField("Add supplement or body care", text: $item)
                        Button("Add") { data.checklist.append(item); item = "" }
                            .buttonStyle(.borderless)
                            .disabled(item.isEmpty || data.checklist.contains(item))
                    }
                }
                Section("Weekly check-in") {
                    field("Weight kg", $new.weight)
                    field("Waist cm", $new.waist)
                    field("Hips cm", $new.hips)
                    field("Thigh cm", $new.thigh)
                    Button("Save") { new.date = Date(); data.entries.append(new); new = Measure() }
                        .disabled(new.weight == nil && new.waist == nil && new.hips == nil && new.thigh == nil)
                }
                if data.entries.contains(where: { $0.weight != nil }) {
                    Section("Weight trend") {
                        Chart(data.entries.filter { $0.weight != nil }) {
                            LineMark(x: .value("Date", $0.date), y: .value("kg", $0.weight ?? 0))
                            PointMark(x: .value("Date", $0.date), y: .value("kg", $0.weight ?? 0))
                        }
                        .chartYScale(domain: .automatic(includesZero: false))
                        .frame(height: 160)
                    }
                }
                Section("History (swipe to delete)") {
                    ForEach(data.entries.reversed()) { m in
                        VStack(alignment: .leading) {
                            Text(m.date, style: .date)
                            Text("Weight \(show(m.weight)), waist \(show(m.waist)), hips \(show(m.hips)), thigh \(show(m.thigh))")
                                .font(.footnote)
                        }
                    }
                    .onDelete { set in
                        let shown = Array(data.entries.reversed())
                        let ids = set.map { shown[$0].id }
                        data.entries.removeAll { ids.contains($0.id) }
                    }
                }
            }
            .scrollDismissesKeyboard(.immediately)
            .navigationTitle("Body")
        }
        .onChange(of: try? JSONEncoder().encode(data)) { _, saved in
            UserDefaults.standard.set(saved, forKey: "body.v1")
        }
    }

    func show(_ v: Double?) -> String { v.map { String(format: "%.1f", $0) } ?? "-" }
    func field(_ name: String, _ value: Binding<Double?>) -> some View {
        LabeledContent(name) {
            TextField("0", value: value, format: .number)
                .keyboardType(.decimalPad).multilineTextAlignment(.trailing)
        }
    }
}

// MARK: - Health.swift

struct HealthRow: Identifiable {
    let name: String, value: String
    var date: Date? = nil
    var id: String { name }
}

struct HealthView: View {
    let store = HKHealthStore()
    @State private var today: [HealthRow] = []
    @State private var latest: [HealthRow] = []
    @State private var sleep: [HealthRow] = []
    @State private var message = ""

    var body: some View {
        NavigationStack {
            List {
                if !message.isEmpty { Text(message) }
                section("Today", today)
                section("Latest readings", latest)
                section("Last night", sleep)
                Text("A dash means no data, or access is off in the Health app.").font(.footnote)
            }
            .navigationTitle("Health")
            .refreshable { await load() }
            .task { await load() }
        }
    }

    func section(_ title: String, _ rows: [HealthRow]) -> some View {
        Section(title) {
            ForEach(rows) { row in
                LabeledContent {
                    Text(row.value)
                } label: {
                    Text(row.name)
                    if let d = row.date { Text(d, format: .dateTime.day().month().hour().minute()) }
                }
            }
        }
    }

    func load() async {
        guard HKHealthStore.isHealthDataAvailable() else { message = "Health isn't available on this device."; return }
        let ids: [HKQuantityTypeIdentifier] = [.bodyMass, .bodyFatPercentage, .heartRate, .restingHeartRate,
            .heartRateVariabilitySDNN, .respiratoryRate, .activeEnergyBurned, .stepCount]
        var types = Set<HKObjectType>(ids.map { HKQuantityType($0) })
        types.insert(HKCategoryType(.sleepAnalysis))
        do {
            try await store.requestAuthorization(toShare: [], read: types)
            let steps = await total(.stepCount, .count())
            let energy = await total(.activeEnergyBurned, .kilocalorie())
            today = [HealthRow(name: "Steps", value: steps),
                     HealthRow(name: "Active energy kcal", value: energy)]
            let perMinute = HKUnit.count().unitDivided(by: .minute())
            var rows: [HealthRow] = []
            rows.append(await last("Weight kg", .bodyMass, .gramUnit(with: .kilo)))
            rows.append(await last("Body fat %", .bodyFatPercentage, .percent(), scale: 100))
            rows.append(await last("Heart rate bpm", .heartRate, perMinute))
            rows.append(await last("Resting heart rate bpm", .restingHeartRate, perMinute))
            rows.append(await last("HRV ms", .heartRateVariabilitySDNN, .secondUnit(with: .milli)))
            rows.append(await last("Breaths per minute", .respiratoryRate, perMinute))
            latest = rows
            sleep = await lastNight()
        } catch { message = error.localizedDescription }
    }

    func total(_ id: HKQuantityTypeIdentifier, _ unit: HKUnit) async -> String {
        let range = HKQuery.predicateForSamples(withStart: cal.startOfDay(for: Date()), end: Date())
        let query = HKStatisticsQueryDescriptor(
            predicate: .quantitySample(type: HKQuantityType(id), predicate: range), options: .cumulativeSum)
        guard let sum = (try? await query.result(for: store))?.sumQuantity() else { return "-" }
        return "\(Int(sum.doubleValue(for: unit)))"
    }

    func last(_ name: String, _ id: HKQuantityTypeIdentifier, _ unit: HKUnit, scale: Double = 1) async -> HealthRow {
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: HKQuantityType(id))],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1)
        guard let s = (try? await query.result(for: store))?.first else { return HealthRow(name: name, value: "-") }
        return HealthRow(name: name, value: String(format: "%.1f", s.quantity.doubleValue(for: unit) * scale), date: s.endDate)
    }

    // Window: 6 pm yesterday to 6 pm today
    func lastNight() async -> [HealthRow] {
        let start = at(Date(), 0).addingTimeInterval(-6 * 3600)
        let range = HKQuery.predicateForSamples(withStart: start, end: start.addingTimeInterval(86400))
        let query = HKSampleQueryDescriptor(
            predicates: [.categorySample(type: HKCategoryType(.sleepAnalysis), predicate: range)],
            sortDescriptors: [SortDescriptor(\.startDate)])
        let samples = (try? await query.result(for: store)) ?? []

        // Merge overlaps so iPhone and Watch records aren't counted twice
        func time(_ values: [HKCategoryValueSleepAnalysis]) -> String {
            var seconds = 0.0
            var end = Date.distantPast
            for s in samples where values.contains(where: { $0.rawValue == s.value }) {
                seconds += max(0, s.endDate.timeIntervalSince(max(s.startDate, end)))
                end = max(end, s.endDate)
            }
            return seconds == 0 ? "-" : "\(Int(seconds) / 3600)h \(Int(seconds) % 3600 / 60)m"
        }
        return [
            HealthRow(name: "Time asleep", value: time([.asleepCore, .asleepDeep, .asleepREM, .asleepUnspecified])),
            HealthRow(name: "Deep", value: time([.asleepDeep])),
            HealthRow(name: "REM", value: time([.asleepREM])),
            HealthRow(name: "Core", value: time([.asleepCore])),
            HealthRow(name: "Awake", value: time([.awake]))
        ]
    }
}
