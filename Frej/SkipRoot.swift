// Entry points for the Android app (Android/app/src/main/kotlin/Main.kt).
// Only compiled by Package.swift; the iOS app starts from FrejApp instead.
import Foundation
import SkipFuse
import SwiftUI

/* SKIP @bridge */public struct FrejRootView : View {
    /* SKIP @bridge */public init() {
    }

    public var body: some View {
        ContentView()
    }
}

/* SKIP @bridge */public final class FrejAppDelegate : Sendable {
    /* SKIP @bridge */public static let shared = FrejAppDelegate()

    private init() {
    }

    /* SKIP @bridge */public func onInit() {}
    /* SKIP @bridge */public func onLaunch() {}
    /* SKIP @bridge */public func onResume() {}
    /* SKIP @bridge */public func onPause() {}
    /* SKIP @bridge */public func onStop() {}
    /* SKIP @bridge */public func onDestroy() {}
    /* SKIP @bridge */public func onLowMemory() {}
}
