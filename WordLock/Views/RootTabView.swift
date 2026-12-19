import SwiftUI

struct RootTabView: View {
    @ObservedObject var viewModel: AppViewModel

    var body: some View {
        TabView {
            DashboardView(viewModel: viewModel)
                .tabItem {
                    Label("ראשי", systemImage: "chart.bar.fill")
                }

            WordBankView(viewModel: viewModel)
                .tabItem {
                    Label("מילים", systemImage: "books.vertical.fill")
                }

            SettingsView(viewModel: viewModel)
                .tabItem {
                    Label("הגדרות", systemImage: "gearshape.fill")
                }
        }
    }
}
