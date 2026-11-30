// Throwaway viewer (mezo-r36n9.247): swipe through the concept pictures at true phone size. Simulator only.
import SwiftUI
import UIKit

@main struct RpgViewer: App {
    private let names = ["1-kantin-16bit", "2-kantin-retro", "3-edzoterem", "4-csata", "5-otthon", "6-terkep", "7-karakter"]
    @State private var page = max(0, UserDefaults.standard.integer(forKey: "page"))
    var body: some Scene {
        WindowGroup {
            TabView(selection: $page) {
                ForEach(names.indices, id: \.self) { i in
                    if let path = Bundle.main.path(forResource: names[i], ofType: "png"), let ui = UIImage(contentsOfFile: path) {
                        Image(uiImage: ui).interpolation(.none).resizable().scaledToFill().ignoresSafeArea().tag(i)
                    }
                }
            }
            .tabViewStyle(.page(indexDisplayMode: .never)).ignoresSafeArea().background(.black).preferredColorScheme(.dark)
        }
    }
}
