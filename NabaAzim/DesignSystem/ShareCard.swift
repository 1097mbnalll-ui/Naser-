import NabaKit
import SwiftUI

/// «بطاقة»: a designed image of a recitation or an ayah, ready to post.
struct ShareCardView: View {
    let title: String
    let subtitle: String
    var ayah: String? = nil
    var night = true

    var body: some View {
        let ink = night ? Color(red: 0.96, green: 0.89, blue: 0.67) : Color(red: 0.23, green: 0.16, blue: 0.07)
        let soft = night ? Color(red: 0.80, green: 0.70, blue: 0.48) : Color(red: 0.43, green: 0.32, blue: 0.13)
        VStack(spacing: 28) {
            Image("Portrait")
                .resizable().scaledToFill()
                .frame(width: 150, height: 150, alignment: .top)
                .clipShape(.circle)
                .overlay(Circle().strokeBorder(soft, lineWidth: 3))
            Text("ناصر القطامي").font(.custom("ArefRuqaa-Bold", size: 84)).foregroundStyle(ink)
            if let ayah {
                Text("﴿\(ayah)﴾")
                    .font(.custom("KFGQPCUthmanicScriptHAFS", size: 50))
                    .lineSpacing(18)
                    .multilineTextAlignment(.center)
                    .foregroundStyle(ink)
                    .padding(.horizontal, 60)
            }
            VStack(spacing: 8) {
                Text(title).font(.custom("NotoNaskhArabic-Bold", size: 56)).foregroundStyle(ink)
                Text(subtitle).font(.system(size: 30)).foregroundStyle(soft)
            }
            Spacer(minLength: 0)
            Text("نبأ عظيم · تلاوات الشيخ ناصر القطامي").font(.system(size: 26, weight: .medium)).foregroundStyle(soft)
        }
        .padding(.vertical, 90)
        .frame(width: 1080, height: 1350)
        .background(
            RadialGradient(colors: night
                           ? [Color(red: 0.19, green: 0.15, blue: 0.09), Color(red: 0.04, green: 0.035, blue: 0.03)]
                           : [Color(red: 0.99, green: 0.96, blue: 0.90), Color(red: 0.93, green: 0.88, blue: 0.78)],
                           center: .init(x: 0.5, y: 0.3), startRadius: 40, endRadius: 900)
        )
        .environment(\.layoutDirection, .rightToLeft)
    }
}

/// Shows the card, lets the listener pick night or day, and shares the picture.
struct ShareCardSheet: View {
    let title: String
    let subtitle: String
    var ayah: String? = nil
    @State private var night = true
    @State private var image: Image?

    var body: some View {
        VStack(spacing: 18) {
            if let image {
                image.resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                    .shadow(color: .black.opacity(0.2), radius: 14, y: 6)
            } else {
                ProgressView().frame(maxHeight: .infinity)
            }
            Picker("المظهر", selection: $night) {
                Text("ليلي").tag(true)
                Text("نهاري").tag(false)
            }
            .pickerStyle(.segmented)
            if let image {
                ShareLink(item: image, preview: SharePreview(title, image: image)) {
                    Text("مشاركة البطاقة").font(.ui(.headline)).frame(maxWidth: .infinity, minHeight: 50)
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
            }
        }
        .padding(24)
        .task(id: night) { render() }
    }

    @MainActor private func render() {
        let renderer = ImageRenderer(content: ShareCardView(title: title, subtitle: subtitle, ayah: ayah, night: night))
        renderer.scale = 1
        if let ui = renderer.uiImage { image = Image(uiImage: ui) }
    }
}
