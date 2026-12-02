import SwiftUI

// 背景: 3x3 のメッシュグラデーション(止まった絵)。中央の点を少しずらして色の溜まりを偏らせる
struct Backdrop: View {
    let theme: Theme
    var body: some View {
        MeshGradient(width: 3, height: 3, points: [
            [0, 0], [0.5, 0], [1, 0],
            [0, 0.6], [0.6, 0.45], [1, 0.4],
            [0, 1], [0.45, 1], [1, 1],
        ], colors: theme.mesh, smoothsColors: true)
        .overlay(RadialGradient(colors: [.clear, .black.opacity(theme.vignette)],
                                center: .center, startRadius: 260, endRadius: 820))
        .ignoresSafeArea()
    }
}

// すりガラスの板(Material は画像書き出しに写らないので、塗り・縁・照り返しで作る)
struct Glass: ViewModifier {
    let theme: Theme
    var radius: CGFloat = 22
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        content
            .background(shape.fill(theme.plateFill))
            .background(shape.fill(LinearGradient(colors: [.white.opacity(theme.dark ? 0.07 : 0.4), .clear],
                                                  startPoint: .topLeading, endPoint: .bottomTrailing)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [theme.capEdgeTop.opacity(0.7), theme.capEdgeBottom],
                                                       startPoint: .top, endPoint: .bottom), lineWidth: 1))
    }
}
extension View {
    func glass(_ theme: Theme, radius: CGFloat = 22) -> some View { modifier(Glass(theme: theme, radius: radius)) }
}
