//
//  SerreRTOSApp.swift
//  Serre RTOS — application iOS de pilotage de la serre (ESP32 + FreeRTOS) en Bluetooth LE
//

import SwiftUI

@main
struct SerreRTOSApp: App {
    @StateObject private var ble = BLEManager()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(ble)
                .preferredColorScheme(.dark)
                .tint(.green)
        }
    }
}
