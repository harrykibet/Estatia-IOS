//
//  estatiaApp.swift
//  estatia
//
//  Created by builder on 5/1/25.
//

import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import CorePlayerUI

@MainActor
class AppDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey : Any]? = nil
    ) -> Bool {
        #if DEBUG
        // Simulator and developer builds use a locally registered App Check
        // debug token. Never use this provider in a production app build.
        let appCheckProviderFactory = AppCheckDebugProviderFactory()
        #else
        // Physical production devices use Apple's App Attest attestation.
        let appCheckProviderFactory = AppAttestProviderFactory()
        #endif
        AppCheck.setAppCheckProviderFactory(appCheckProviderFactory)

        // App Check must be configured before any Firebase service is initialized.
        FirebaseApp.configure()
        return true
    }

    func application(
        _ application: UIApplication,
        handleEventsForBackgroundURLSession identifier: String,
        completionHandler: @escaping () -> Void
    ) {
        PlayerBackgroundSessionEvents.handle(
            identifier: identifier,
            completionHandler: completionHandler
        )
    }
}

@main
struct YourApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var delegate
    private let container: AppDIContainer
    @StateObject private var navigationState: NavigationState
    @StateObject private var coordinator: AppCoordinator

    init() {
        let container = AppDIContainer()
        self.container = container

        // Initialize NavigationState first so it can be passed into the coordinator
        let navState = NavigationState()
        _navigationState = StateObject(wrappedValue: navState)
        _coordinator = StateObject(wrappedValue: AppCoordinator(container: container, navigationState: navState))
    }

    var body: some Scene {
        WindowGroup {
            let actions = AppNavigationController(state: navigationState).makeActions()

            coordinator.makeRootView()
                .environment(\.di, container)
                .environment(\.navigation, actions)
                .environmentObject(navigationState)
        }
    }
}
