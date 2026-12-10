import Data
import Domain
import Presentation
import SwiftUI

@main
struct TaxGongjeHelperApp: App {
    @State private var model = AppContainer.makeAppViewModel()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
        }
    }
}
