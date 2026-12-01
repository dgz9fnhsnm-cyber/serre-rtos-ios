//
//  SerreProtocol.swift
//  Format des trames Bluetooth échangées avec l'ESP32.
//  Doit rester identique à config.h (UUID) et ble_server.h (trames) du firmware.
//

import Foundation

/// Identifiants BLE du service de la serre.
enum SerreBLE {
    static let serviceUUIDString = "a6cf0001-dc14-434b-a518-53fca24dc156"
    static let stateUUIDString   = "a6cf0002-dc14-434b-a518-53fca24dc156"
    static let commandUUIDString = "a6cf0003-dc14-434b-a518-53fca24dc156"
    static let protocolVersion: UInt8 = 1
    static let stateFrameSize = 16
}

/// Codes des trames de commande (octet 0), suivis d'une valeur sur 1 octet.
enum SerreCommand: UInt8 {
    case mode = 0x01               // 0 = MANUEL, 1 = AUTO
    case temperatureTarget = 0x02  // consigne en °C
    case humidityTarget = 0x03     // consigne en %
    case pump = 0x04               // 0 = OFF, 1 = ON (passe en MANUEL)
    case fan = 0x05                // 0 = OFF, 1 = ON (passe en MANUEL)
    case emergencyStop = 0x06      // sans valeur
    case lcdTarget = 0x07          // 0 = température, 1 = humidité
}

/// Bornes et pas des consignes (identiques à config.h).
enum SerreLimits {
    static let temperature = 15...35
    static let humidity = 20...80
    static let temperatureStep = 1
    static let humidityStep = 5
    static let temperatureHysteresis = 1   // ventilateur ON si T > consigne + 1 °C
    static let humidityHysteresis = 5      // pompe ON si H < consigne - 5 %
}

/// État de la serre décodé depuis la trame de 16 octets (little-endian).
struct SerreState: Equatable {
    let temperature: Double          // °C
    let humidity: Double             // %
    let temperatureTarget: Int       // °C
    let humidityTarget: Int          // %
    let modeAuto: Bool
    let pumpOn: Bool
    let fanOn: Bool
    let lcdTargetIsHumidity: Bool
    let sensorsValid: Bool
    let temperatureMillivolts: Int
    let moistureMillivolts: Int
    let uptimeSeconds: UInt32

    init?(data: Data) {
        let b = [UInt8](data)
        guard b.count >= SerreBLE.stateFrameSize, b[0] == SerreBLE.protocolVersion else { return nil }

        func u16(_ i: Int) -> UInt16 {
            UInt16(b[i]) | (UInt16(b[i + 1]) << 8)
        }

        temperature = Double(Int16(bitPattern: u16(1))) / 10.0
        humidity = Double(u16(3)) / 10.0
        temperatureTarget = Int(b[5])
        humidityTarget = Int(b[6])

        let flags = b[7]
        modeAuto = (flags & 0x01) != 0
        pumpOn = (flags & 0x02) != 0
        fanOn = (flags & 0x04) != 0
        lcdTargetIsHumidity = (flags & 0x08) != 0
        sensorsValid = (flags & 0x10) != 0

        temperatureMillivolts = Int(u16(8))
        moistureMillivolts = Int(u16(10))
        uptimeSeconds = UInt32(b[12]) | (UInt32(b[13]) << 8) | (UInt32(b[14]) << 16) | (UInt32(b[15]) << 24)
    }
}

/// Point de l'historique affiché dans les graphiques.
struct SerreSample: Identifiable {
    let id = UUID()
    let date: Date
    let temperature: Double
    let humidity: Double
}

enum SerreFormat {
    /// Nombre avec une décimale, au format de la langue du téléphone (24,6 en français).
    static func decimal(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(1)))
    }

    /// Durée lisible à partir d'un nombre de secondes.
    static func uptime(_ seconds: UInt32) -> String {
        let total = Int(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        return hours > 0 ? "\(hours) h \(minutes) min" : "\(minutes) min \(secs) s"
    }
}

extension ClosedRange {
    /// Ramène une valeur dans l'intervalle.
    func clamp(_ value: Bound) -> Bound {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
