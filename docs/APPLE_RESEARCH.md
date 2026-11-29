# بحث: تصميم وتطوير تطبيقات أبل (نوفمبر ٢٠٢٦)

ملخص لما قرأناه من صفحات أبل نفسها (إرشادات الواجهات HIG، وتوثيق SwiftUI، وجلسات WWDC25 وWWDC26، وإرشادات مراجعة App Store). كل نقطة عليها مصدرها. ما لم يمكن التحقق منه مكتوب أنه غير مؤكد.

> **الوضع الحالي:** iOS 27 هو الإصدار الحالي (WWDC26 في يونيو ٢٠٢٦)، وXcode 27.2 هو الأحدث. الرفع إلى App Store يتطلب Xcode 26 أو أحدث مع SDK الخاص بـ iOS 26 على الأقل.
> https://developer.apple.com/news/upcoming-requirements/ · https://developer.apple.com/xcode/system-requirements/

---

## ١. Liquid Glass: أين يُستخدم وأين لا

| القاعدة | ماذا فعلنا في التطبيق |
|---|---|
| الزجاج **لطبقة التنقل والتحكم فقط** (شريط التبويب، الأزرار العائمة، المشغّل الصغير)، **لا للمحتوى** مثل القوائم والبطاقات. | المحتوى (الصفوف، الخانات، «أكمل») بلا زجاج. الزجاج فقط في شريط التبويب والمشغّل الصغير، ويرسمه النظام تلقائيًا. |
| «استخدمه باعتدال»: المكوّنات القياسية تأخذه تلقائيًا. | استخدمنا `TabView` و`tabViewBottomAccessory` القياسيين بدل رسم زجاج يدوي. |
| لا زجاج فوق زجاج. | محتوى المشغّل الصغير بلا خلفية خاصة. |
| اللون في المحتوى لا في الأشرطة، ولون مميز واحد. | لون برونزي/ذهبي واحد، يظهر في «أكمل» وزر التشغيل والعنصر الحالي. |
| النظام يتكفل بـ «تقليل الشفافية» و«زيادة التباين» و«تقليل الحركة». | لا تأثيرات زجاج مخصصة تحتاج اختبارًا منفصلًا. |

المصادر: https://developer.apple.com/design/human-interface-guidelines/materials · https://developer.apple.com/videos/play/wwdc2025/219/ · https://developer.apple.com/documentation/technologyoverviews/adopting-liquid-glass

**الجديد بعد iOS 26:**
- iOS 26.1 أضاف للمستخدم خيار «شفاف / ملوّن» للزجاج.
- iOS 27 حوّله إلى شريط تحكم، والتطبيقات تتأقلم معه تلقائيًا.

## ٢. واجهات SwiftUI المستخدمة

| الواجهة | التوفر | الاستخدام |
|---|---|---|
| `Tab(role: .search)` | iOS 18 | تبويب البحث المنفصل في آخر الشريط |
| `tabViewBottomAccessory(isEnabled:content:)` | **iOS 26.1** | المشغّل الصغير، يختفي حين لا توجد تلاوة |
| `@Environment(\.tabViewBottomAccessoryPlacement)` | iOS 26 | `.inline` حين يُصغَّر الشريط ← نعرض سطرًا واحدًا |
| `tabBarMinimizeBehavior(.onScrollDown)` | iOS 26 | الشريط يصغر مع التمرير (آيفون فقط) |
| `glassEffect(_:in:)`، `.buttonStyle(.glass)` | iOS 26 | جاهزة في `Theme.swift` إن احتجناها |
| أوراق الارتفاع الجزئي بخلفية زجاجية | iOS 26 | «يُشغَّل الآن»، بدون `presentationBackground` كما توصي أبل |

المصادر: https://developer.apple.com/documentation/swiftui/view/tabviewbottomaccessory(isenabled:content:) · https://developer.apple.com/documentation/swiftui/tabviewbottomaccessoryplacement · https://developer.apple.com/documentation/swiftui/tabbarminimizebehavior · https://developer.apple.com/videos/play/wwdc2025/323/

**لذلك الحد الأدنى للتطبيق iOS 26.1:** يعطي Liquid Glass كاملًا وإخفاء المشغّل الصغير بدون حلول بديلة.

## ٣. شريط التبويب والتنقل
- «استخدم شريط التبويب للتنقل، لا للأوامر».
- قلّل عدد التبويبات، وأعطِ كل تبويب اسمًا بكلمة واحدة، وفضّل رموز SF Symbols المعبأة. لا تُخفِ تبويبًا ولا تعطّله.
- **عندنا:** «استمع» و«مكتبتي» والبحث.
- زر الرجوع قياسي، بلا كلمة «رجوع». العنوان أقل من ١٥ حرفًا.

https://developer.apple.com/design/human-interface-guidelines/tab-bars · https://developer.apple.com/design/human-interface-guidelines/toolbars

## ٤. العربية والاتجاه
- خط النظام **SF Arabic** للواجهة، ولا يُضمَّن خط النظام في التطبيق.
  - **عندنا:** النسخ (Noto Naskh Arabic، رخصة OFL) للعناوين الكبيرة والأرقام فقط، ويكبر مع حجم الخط عبر `relativeTo:`.
- الحجم الافتراضي ١٧ نقطة، والأدنى ١١. لا أوزان رفيعة. ادعم التكبير حتى ٢٠٠٪.
- **ما ينعكس:** زر الرجوع (يشير لليمين)، والتنقل للأمام والخلف.
- **ما لا ينعكس:** أزرار التشغيل والتقديم والترجيع وشريط التقدّم. هذه قاعدة `UISemanticContentAttribute.playback`.
  - **عندنا:** صف أزرار التشغيل وشريط التقدّم مثبتان من اليسار لليمين.
- الأرقام: يجوز الهندية (١٢٣) أو الغربية، ولا تُعكس خانات الرقم الواحد.

https://developer.apple.com/design/human-interface-guidelines/right-to-left · https://developer.apple.com/documentation/uikit/uisemanticcontentattribute/playback · https://developer.apple.com/design/human-interface-guidelines/typography

## ٥. الألوان والوضع الغامق
- كل لون مخصص له نسخة فاتحة ونسخة غامقة.
  - **عندنا:** في Asset Catalog: الخلفية، ولون الغلاف، والنص الثانوي، واللون المميز.
- **«تجنّب إعداد مظهر خاص بالتطبيق»:** التطبيق يتبع إعداد الجهاز. لذلك **حذفنا** خيار فاتح/غامق من الإعدادات.
- التباين ٤٫٥:١ على الأقل للنص الصغير.

https://developer.apple.com/design/human-interface-guidelines/dark-mode · https://developer.apple.com/design/human-interface-guidelines/color

## ٦. اللمس والمسافات
- منطقة اللمس ٤٤×٤٤ نقطة على الأقل.
  - **عندنا:** كل زر نصي في شاشة التشغيل وأرقام السنين بارتفاع ٤٤ على الأقل.
- الزوايا متحدة المركز، والكبسولة قرب حواف الشاشة.

https://developer.apple.com/design/human-interface-guidelines/buttons · https://developer.apple.com/videos/play/wwdc2025/356/

## ٧. أيقونة التطبيق
- منذ iOS 26 تُصمم بـ **Icon Composer**: ملف `.icon` بطبقات ومقاس ١٠٢٤.
- ستة مظاهر: افتراضي، وغامق، وشفاف فاتح، وشفاف غامق، وملوّن فاتح، وملوّن غامق.
- «فضّل الرسوم على الصور»، و«تجنّب الخلفية السوداء»، ولا ظلال أو تأثيرات مدمجة.
- **عندنا الآن:** أيقونة PNG مؤقتة (هلال وكلمة «نبأ»). قبل النشر تُعاد في Icon Composer بطبقات، ويجب ألا تكون صورة الشيخ.

https://developer.apple.com/documentation/xcode/creating-your-app-icon-using-icon-composer · https://developer.apple.com/design/human-interface-guidelines/app-icons

## ٨. الصوت
- جلسة الصوت `.playback`: تعمل مع زر الصامت وفي الخلفية. تُفعَّل عند بدء التشغيل، لا عند فتح التطبيق.
  - **عندنا:** `.playback` مع وضع `.spokenAudio` وسياسة `.longFormAudio`.
- فصل السماعة يوقف التشغيل فورًا، والاستئناف بعد المقاطعة فقط إذا قال النظام `shouldResume`.
- شاشة القفل: `MPNowPlayingInfoCenter` و`MPRemoteCommandCenter`.
  - التالي/السابق = السورة التالية/السابقة داخل التلاوة.
  - السحب على شريط شاشة القفل عبر `changePlaybackPositionCommand`.
  - ملاحظة: iOS 27 أضاف إطار **NowPlaying** الجديد، ويُمنع خلطه مع الإطار القديم. ننتقل إليه حين يصير الحد الأدنى iOS 27.
- التنزيل: جلسة `URLSession` خلفية، والملفات في Application Support مستثناة من نسخ iCloud، وتُنقل قبل انتهاء دالة الاستلام.

https://developer.apple.com/design/human-interface-guidelines/playing-audio · https://developer.apple.com/documentation/avfoundation/configuring-your-app-for-media-playback · https://developer.apple.com/documentation/nowplaying · https://developer.apple.com/documentation/foundation/downloading-files-in-the-background

## ٩. إرشادات مراجعة App Store (آخر تحديث ١٦ أكتوبر ٢٠٢٦): **الأهم**

| البند | النص المختصر | ماذا يعني لنا |
|---|---|---|
| **5.2.1** | لا تستخدم مواد محمية لطرف ثالث بدون إذن | التسجيلات وصورة الشيخ واسم «نبأ عظيم» تحتاج إذنًا |
| **5.2.2** | محتوى خدمة خارجية يحتاج إذنًا صريحًا حسب شروطها، و«يجب تقديم الإذن عند الطلب» | archive.org والموقع المصدر |
| **5.2.3** | **لا تنزيل لوسائط من مصادر خارجية بدون إذن صريح** | ميزة «تنزيل» تحتاج إذنًا مكتوبًا تحديدًا |
| 2.3.9 | أنت مسؤول عن حقوق كل ما في الأيقونة ولقطات الشاشة | لا صورة الشيخ في الأيقونة بدون إذن |
| 4.2 / 4.2.2 | ليس موقعًا معاد تغليفه، ولا مجمّع روابط | التطبيق أصلي بالكامل بميزات لا يوفرها الموقع (شاشة القفل، الفصول، التنزيل، الاقتراح حسب الوقت) |
| 4.3 | لا تكرار تطبيقات متشابهة | تطبيق واحد فقط |
| 1.1.5 | لا اقتباسات دينية غير دقيقة | أسماء السور من مصدر واحد موثوق، ولا نصوص آيات بلا تحقق |
| 2.5.4 | الخلفية للصوت فقط | `UIBackgroundModes = audio` فقط |
| **5.1.1** | **رابط سياسة الخصوصية في App Store Connect وداخل التطبيق** حتى لو لا تجمع بيانات | رابط في الإعدادات، والعنوان الحالي **مؤقت** ويجب استبداله |

**إثبات الحقوق:** خطاب أو بريد موقّع من الشيخ أو مكتبه، ومن صاحب الموقع. يذكر اسم التطبيق والمطوّر، ويمنح البث والتنزيل واستخدام الاسم والصورة. يُرفق في App Store Connect في خانة المرفقات، مع شرح في ملاحظات المراجعة.
https://developer.apple.com/app-store/review/guidelines/ · https://developer.apple.com/distribute/app-review/

## ١٠. النشر
- **عضوية المطوّر:** ٩٩ دولارًا سنويًا.
- **TestFlight:** حتى ١٠٠ مختبر داخلي و١٠٬٠٠٠ خارجي.
- **لقطات الشاشة:** مطلوبة لمقاس آيفون بالجزيرة الديناميكية (مثل ١٢٠٦×٢٦٢٢).
- **التصنيف العمري:** استبيان جديد، ويُتوقع ٤+.
- **التشفير:** `ITSAppUsesNonExemptEncryption = NO` يُسقط استبيان التشفير عند كل رفع، وهو مضاف في `Config/Info.plist`.
- **ملف الخصوصية:** `PrivacyInfo.xcprivacy` مضاف، ويذكر سبب استخدام UserDefaults (CA92.1) وأحجام الملفات (C617.1). تأكد منها في Xcode.
- **لغة المتجر:** في السعودية والإمارات والكويت وقطر ومصر اللغة الافتراضية للمتجر إنجليزية والعربية إضافية، فاكتب وصف المتجر بالعربية والإنجليزية.

https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications · https://developer.apple.com/testflight/

## ١١. لاحقًا
- **CarPlay:** يحتاج طلب صلاحية من أبل (https://developer.apple.com/contact/carplay) وتوقيعًا يدويًا.
- **Siri:** عبر `AudioPlaybackIntent` وApp Shortcuts. دعم العبارات العربية **غير مؤكد** ويحتاج تجربة على جهاز.
- **ودجت وLive Activity:** شاشة القفل تغطيها أصلًا شاشة «يُشغَّل الآن» الخاصة بالنظام.

## غير مؤكد
- شروط archive.org ورخصة كل ملف، وهل كل التحويلات عبر HTTPS: لم نصل لـ archive.org من بيئة البحث. **جرّب التشغيل على جهاز حقيقي.**
- دعم عبارات Siri بالعربية.
