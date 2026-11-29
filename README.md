# نبأ عظيم: تطبيق آيفون

تطبيق آيفون أصلي (SwiftUI) لتلاوات الشيخ ناصر القطامي، مرتبة بالسنين الهجرية. الواجهة عربية بالكامل، بوضعين فاتح وغامق، وبتصميم iOS 26 (Liquid Glass).

- **البروميت الكامل للمشروع:** [`PROMPT.md`](PROMPT.md)
- **بحث إرشادات أبل:** [`docs/APPLE_RESEARCH.md`](docs/APPLE_RESEARCH.md)
- **التصميم المعتمد:** [`design/approved-home.png`](design/approved-home.png)

## التشغيل على جهاز Mac

يحتاج **Xcode 26.1 أو أحدث** (الأفضل Xcode 27) وmacOS المناسب له.

1. افتح `NabaAzim.xcodeproj`.
2. من **Signing & Capabilities**:
   - اختر فريقك (Team).
   - المعرّف (Bundle Identifier) هو `io.github.mbnalll.nabaazim`، بنفس نمط تطبيق «ترجمان».
3. اختر محاكي آيفون (iOS 26.1 أو أحدث) واضغط ⌘R.

**اختبارات المنطق:** من Xcode اختر مخطط `NabaKit` ثم ⌘U، أو من الطرفية:

```sh
cd NabaKit && swift test
```

## الهيكل

```
NabaAzim.xcodeproj      مشروع Xcode (مجلد متزامن: أي ملف تضيفه في NabaAzim/ يدخل تلقائيًا)
Config/Info.plist       تشغيل الصوت في الخلفية، والخط، وإعفاء التشفير
NabaAzim/
  App/                  نقطة البداية، والتبويبات، والمسارات
  Player/               التشغيل، وشاشة القفل، ومؤقت النوم، والتنزيل
  Library/              المفضلة والسجل والعلامات (SwiftData)
  Features/             الرئيسية، والسنة، والسورة، والتشغيل، ومكتبتي، والبحث
  DesignSystem/         الألوان والخطوط والمكوّنات
  Resources/            catalog.json، والأيقونة، والصورة، والخط، وملف الخصوصية
NabaKit/                منطق بلا واجهة، مع اختباراته:
                        النماذج، والعربية، و«مقترح لهذا الوقت»، والبحث
tools/build_catalog.py  يبني catalog.json من بيانات الموقع
```

## تحديث البيانات

```sh
git clone --depth 1 https://github.com/nasser-qatami/qatami /tmp/qatami
python3 tools/build_catalog.py /tmp/qatami/index.html
```

## الرفع إلى TestFlight

بنفس طريقة تطبيق «ترجمان»:
1. في App Store Connect: أنشئ تطبيقًا جديدًا باسم «نبأ عظيم» بالمعرّف `io.github.mbnalll.nabaazim`.
2. في هذا المستودع على GitHub: Settings ← Secrets and variables ← Actions، وأضف الأسرار الأربعة نفسها الموجودة في مستودع `Sony`:
   `APPLE_TEAM_ID`، `ASC_KEY_ID`، `ASC_ISSUER_ID`، `ASC_KEY_P8`.
3. من تبويب Actions: اختر «iOS build» ثم «Run workflow» مع تفعيل «Upload to TestFlight».

## قبل النشر على App Store

إرشادات App Store 5.2.1 و5.2.2 و5.2.3 و5.1.1. التفاصيل في `docs/APPLE_RESEARCH.md`.

- [ ] **إذن مكتوب** من الشيخ أو مكتبه، ومن صاحب الموقع: البث، والتنزيل، والاسم، والصورة.
- [ ] رابط **سياسة خصوصية** حقيقي بدل الرابط المؤقت في `SettingsView`.
- [ ] أيقونة نهائية بـ **Icon Composer** بطبقات ومظاهرها الستة، بدون صورة شخصية.
- [ ] تجربة التشغيل من archive.org على جهاز حقيقي.
