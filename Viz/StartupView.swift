import SwiftUI

/// Matches the supplied startup artwork while the first app frame is prepared.
struct StartupView: View {
    var body: some View {
        GeometryReader { geometry in
            let isPad = UIDevice.current.userInterfaceIdiom == .pad
            let asset = !isPad ? "SplashPhone" : geometry.size.width > geometry.size.height ? "SplashPadLandscape" : "SplashPadPortrait"
            ZStack {
                Color(red: 16 / 255, green: 21 / 255, blue: 19 / 255)
                Image(asset).resizable().scaledToFit()
                    .frame(width: geometry.size.width, height: geometry.size.height)
            }.ignoresSafeArea()
        }.accessibilityHidden(true)
    }
}
