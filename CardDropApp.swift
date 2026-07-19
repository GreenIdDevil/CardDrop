//
//  CardDropApp.swift
//  CardDrop
//
//  Created by Rodney Smith on 7/17/26.
//

import SwiftUI

@main
struct CardDropApp: App {
    var body: some Scene {
        WindowGroup {
            SplashScreenView {
                BiometricGate {
                    AllowancePassHomeView()
                }
            }
        }
    }
}
