// Throwaway viewer (mezo-r36n9.247): swipe through the concept pictures at true phone size. Simulator only.
import SwiftUI
import UIKit

@main struct RpgViewer: App {
    private let names = Bundle.main.paths(forResourcesOfType: "png", inDirectory: nil).sorted()
    @State private var page = max(0, UserDefaults.standard.integer(forKey: "page"))
    var body: some Scene {
        WindowGroup {
            TabView(selection: $page) {
                ForEach(names.indices, id: \.self) { i in
                    if let ui = UIImage(contentsOfFile: names[i]) {
                        ScrollView(.vertical) { Image(uiImage: ui).interpolation(.none).resizable().scaledToFit() }
                            .scrollIndicators(.hidden).scrollBounceBehavior(.basedOnSize).ignoresSafeArea().tag(i)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never)).ignoresSafeArea().background(.black).preferredColorScheme(.dark)
        }
    }
}
