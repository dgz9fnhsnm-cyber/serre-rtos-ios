//
//  BLEManager.swift
//  Connexion Bluetooth Low Energy à la serre (CoreBluetooth, rôle « central »).
//  Recherche le service de la serre, s'abonne aux notifications d'état et envoie les commandes.
//

import Foundation
import CoreBluetooth

final class BLEManager: NSObject, ObservableObject {

    enum Link: Equatable {
        case starting, bluetoothOff, unauthorized, unsupported, scanning, connecting, connected
    }

    @Published private(set) var link: Link = .starting
    @Published private(set) var state: SerreState?
    @Published private(set) var history: [SerreSample] = []
    @Published private(set) var lastUpdate: Date?

    private let serviceUUID = CBUUID(string: SerreBLE.serviceUUIDString)
    private let stateUUID = CBUUID(string: SerreBLE.stateUUIDString)
    private let commandUUID = CBUUID(string: SerreBLE.commandUUIDString)

    /// 5 minutes d'historique à raison d'une trame par seconde.
    private let maxHistory = 300

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var commandCharacteristic: CBCharacteristic?

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    var isReady: Bool { link == .connected }

    // MARK: - Recherche et connexion

    func startScan() {
        guard central.state == .poweredOn else { return }
        if let current = peripheral {
            central.cancelPeripheralConnection(current)
        }
        resetConnection()
        link = .scanning
        central.scanForPeripherals(withServices: [serviceUUID], options: nil)
    }

    private func resetConnection() {
        peripheral = nil
        commandCharacteristic = nil
    }

    // MARK: - Commandes vers la serre

    func setMode(auto: Bool) {
        send(.mode, auto ? 1 : 0)
    }

    func setTemperatureTarget(_ value: Int) {
        send(.temperatureTarget, UInt8(clamping: SerreLimits.temperature.clamp(value)))
    }

    func setHumidityTarget(_ value: Int) {
        send(.humidityTarget, UInt8(clamping: SerreLimits.humidity.clamp(value)))
    }

    func setPump(_ on: Bool) {
        send(.pump, on ? 1 : 0)
    }

    func setFan(_ on: Bool) {
        send(.fan, on ? 1 : 0)
    }

    func emergencyStop() {
        send(.emergencyStop, nil)
    }

    private func send(_ command: SerreCommand, _ value: UInt8?) {
        guard let peripheral, let commandCharacteristic else { return }
        var bytes: [UInt8] = [command.rawValue]
        if let value {
            bytes.append(value)
        }
        peripheral.writeValue(Data(bytes), for: commandCharacteristic, type: .withResponse)
    }

    // MARK: - Réception de l'état

    private func handle(_ data: Data) {
        guard let decoded = SerreState(data: data) else { return }
        let now = Date()
        state = decoded
        lastUpdate = now
        history.append(SerreSample(date: now, temperature: decoded.temperature, humidity: decoded.humidity))
        if history.count > maxHistory {
            history.removeFirst(history.count - maxHistory)
        }
    }
}

// MARK: - CBCentralManagerDelegate

extension BLEManager: CBCentralManagerDelegate {

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            startScan()
        case .poweredOff:
            resetConnection()
            link = .bluetoothOff
        case .unauthorized:
            link = .unauthorized
        case .unsupported:
            link = .unsupported
        default:
            link = .starting
        }
    }

    func centralManager(_ central: CBCentralManager,
                        didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any],
                        rssi RSSI: NSNumber) {
        central.stopScan()
        self.peripheral = peripheral
        peripheral.delegate = self
        link = .connecting
        central.connect(peripheral, options: nil)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceUUID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        resetConnection()
        startScan()
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        // Reconnexion automatique dès que la serre est de nouveau à portée
        resetConnection()
        startScan()
    }
}

// MARK: - CBPeripheralDelegate

extension BLEManager: CBPeripheralDelegate {

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard error == nil else { return }
        for service in peripheral.services ?? [] where service.uuid == serviceUUID {
            peripheral.discoverCharacteristics([stateUUID, commandUUID], for: service)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        guard error == nil else { return }
        for characteristic in service.characteristics ?? [] {
            if characteristic.uuid == stateUUID {
                peripheral.setNotifyValue(true, for: characteristic)
                peripheral.readValue(for: characteristic)
            } else if characteristic.uuid == commandUUID {
                commandCharacteristic = characteristic
                link = .connected
            }
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard error == nil, characteristic.uuid == stateUUID, let data = characteristic.value else { return }
        handle(data)
    }
}
