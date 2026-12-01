//
//  ContentView.swift
//  Écran principal : mesures, mode, consignes, commandes directes et historique.
//

import SwiftUI
import Charts
import UIKit

struct ContentView: View {
    @EnvironmentObject private var ble: BLEManager

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    ConnectionBanner()

                    if let state = ble.state {
                        MeasuresRow(state: state)
                        Group {
                            ModeCard(state: state)
                            SetpointsCard(state: state)
                            ManualCard(state: state)
                        }
                        .disabled(!ble.isReady)
                        .opacity(ble.isReady ? 1.0 : 0.5)
                        HistoryCard(samples: ble.history)
                        FooterInfo(state: state, lastUpdate: ble.lastUpdate)
                    } else {
                        WaitingView()
                    }
                }
                .padding()
            }
            .navigationTitle("Serre RTOS")
        }
    }
}

// MARK: - Bandeau de connexion

struct ConnectionBanner: View {
    @EnvironmentObject private var ble: BLEManager

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(dotColor)
                .frame(width: 10, height: 10)
            Text(message)
                .font(.subheadline.weight(.semibold))
            Spacer()
            if ble.link == .scanning || ble.link == .connecting {
                ProgressView()
            } else if ble.link == .bluetoothOff || ble.link == .starting {
                EmptyView()
            } else if ble.link != .connected && ble.link != .unsupported {
                Button("Rechercher") { ble.startScan() }
                    .buttonStyle(.bordered)
            }
        }
        .padding(12)
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }

    private var dotColor: Color {
        switch ble.link {
        case .connected:
            return .green
        case .scanning, .connecting, .starting:
            return .orange
        case .bluetoothOff, .unauthorized, .unsupported:
            return .red
        }
    }

    private var message: String {
        switch ble.link {
        case .starting: return "Initialisation du Bluetooth…"
        case .bluetoothOff: return "Bluetooth désactivé"
        case .unauthorized: return "Bluetooth non autorisé (Réglages)"
        case .unsupported: return "Bluetooth LE indisponible"
        case .scanning: return "Recherche de la serre…"
        case .connecting: return "Connexion à la serre…"
        case .connected: return "Connecté à la serre"
        }
    }
}

// MARK: - Attente de la première trame

struct WaitingView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "leaf.fill")
                .font(.system(size: 48))
                .foregroundStyle(.green)
            Text("En attente des mesures de la serre")
                .font(.headline)
            Text("Allume la carte ESP32 et reste à portée Bluetooth : la connexion est automatique.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.top, 40)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Mesures

struct MeasuresRow: View {
    let state: SerreState

    var body: some View {
        HStack(spacing: 12) {
            MeasureCard(title: "Température",
                        systemImage: "thermometer",
                        value: SerreFormat.decimal(state.temperature),
                        unit: "°C",
                        detail: "Consigne \(state.temperatureTarget) °C",
                        actuator: "Ventilateur",
                        actuatorOn: state.fanOn,
                        tint: .orange)
            MeasureCard(title: "Humidité sol",
                        systemImage: "drop.fill",
                        value: SerreFormat.decimal(state.humidity),
                        unit: "%",
                        detail: "Consigne \(state.humidityTarget) %",
                        actuator: "Pompe",
                        actuatorOn: state.pumpOn,
                        tint: .cyan)
        }
    }
}

struct MeasureCard: View {
    let title: String
    let systemImage: String
    let value: String
    let unit: String
    let detail: String
    let actuator: String
    let actuatorOn: Bool
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: systemImage)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(tint)
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(value)
                    .font(.system(size: 36, weight: .bold, design: .rounded))
                    .minimumScaleFactor(0.6)
                    .lineLimit(1)
                Text(unit)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(tint)
            }
            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("\(actuator) : \(actuatorOn ? "ON" : "OFF")")
                .font(.caption.weight(.bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(actuatorOn ? tint.opacity(0.3) : Color.gray.opacity(0.2), in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Conteneur de section

struct SectionCard<Content: View>: View {
    let title: String
    let systemImage: String
    let content: Content

    init(title: String, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label(title, systemImage: systemImage)
                .font(.headline)
            content
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}

// MARK: - Mode AUTO / MANUEL

struct ModeCard: View {
    @EnvironmentObject private var ble: BLEManager
    let state: SerreState

    var body: some View {
        SectionCard(title: "Mode", systemImage: "slider.horizontal.3") {
            Picker("Mode", selection: Binding(get: { state.modeAuto }, set: { ble.setMode(auto: $0) })) {
                Text("AUTO").tag(true)
                Text("MANUEL").tag(false)
            }
            .pickerStyle(.segmented)
            Text(state.modeAuto
                 ? "Régulation automatique par hystérésis, assurée par FreeRTOS."
                 : "Pompe et ventilateur commandés à la main.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

// MARK: - Consignes

struct SetpointsCard: View {
    @EnvironmentObject private var ble: BLEManager
    let state: SerreState

    var body: some View {
        SectionCard(title: "Consignes", systemImage: "target") {
            SetpointRow(label: "Température",
                        unit: "°C",
                        value: state.temperatureTarget,
                        step: SerreLimits.temperatureStep,
                        range: SerreLimits.temperature,
                        presets: [22, 25, 28],
                        tint: .orange,
                        detail: "Ventilateur ON si T > \(state.temperatureTarget + SerreLimits.temperatureHysteresis) °C",
                        apply: { ble.setTemperatureTarget($0) })
            Divider()
            SetpointRow(label: "Humidité du sol",
                        unit: "%",
                        value: state.humidityTarget,
                        step: SerreLimits.humidityStep,
                        range: SerreLimits.humidity,
                        presets: [40, 50, 65],
                        tint: .cyan,
                        detail: "Pompe ON si H < \(state.humidityTarget - SerreLimits.humidityHysteresis) %",
                        apply: { ble.setHumidityTarget($0) })
        }
    }
}

struct SetpointRow: View {
    let label: String
    let unit: String
    let value: Int
    let step: Int
    let range: ClosedRange<Int>
    let presets: [Int]
    let tint: Color
    let detail: String
    let apply: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(label)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(tint)
                    Text("\(value) \(unit)")
                        .font(.title2.weight(.bold))
                    Text(detail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                StepButton(systemImage: "minus", tint: tint, enabled: value - step >= range.lowerBound) {
                    apply(range.clamp(value - step))
                }
                StepButton(systemImage: "plus", tint: tint, enabled: value + step <= range.upperBound) {
                    apply(range.clamp(value + step))
                }
            }
            HStack(spacing: 8) {
                Text("Préréglages")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                ForEach(presets, id: \.self) { preset in
                    Button("\(preset) \(unit)") { apply(preset) }
                        .buttonStyle(.bordered)
                        .tint(preset == value ? tint : .gray)
                        .font(.caption.weight(.semibold))
                }
            }
        }
    }
}

struct StepButton: View {
    let systemImage: String
    let tint: Color
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.bold))
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.bordered)
        .tint(tint)
        .disabled(!enabled)
    }
}

// MARK: - Commandes directes et arrêt d'urgence

struct ManualCard: View {
    @EnvironmentObject private var ble: BLEManager
    let state: SerreState

    var body: some View {
        SectionCard(title: "Commandes directes", systemImage: "hand.raised.fill") {
            if state.modeAuto {
                Text("En mode AUTO, la régulation pilote la pompe et le ventilateur.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Passer en MANUEL") { ble.setMode(auto: false) }
                    .buttonStyle(.bordered)
            } else {
                Toggle(isOn: Binding(get: { state.pumpOn }, set: { ble.setPump($0) })) {
                    Label("Pompe FIT0910", systemImage: "drop.fill")
                }
                .tint(.cyan)
                Toggle(isOn: Binding(get: { state.fanOn }, set: { ble.setFan($0) })) {
                    Label("Ventilateur", systemImage: "fan.fill")
                }
                .tint(.orange)
            }
            Button(role: .destructive) {
                UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
                ble.emergencyStop()
            } label: {
                Label("Arrêt d'urgence", systemImage: "exclamationmark.octagon.fill")
                    .font(.headline)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 6)
            }
            .buttonStyle(.borderedProminent)
            .tint(.red)
        }
    }
}

// MARK: - Historique

struct HistoryCard: View {
    let samples: [SerreSample]

    var body: some View {
        SectionCard(title: "Historique (5 min)", systemImage: "chart.xyaxis.line") {
            if samples.count < 2 {
                Text("Collecte des mesures en cours…")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                Text("Température (°C)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.orange)
                Chart(samples) { sample in
                    LineMark(x: .value("Heure", sample.date),
                             y: .value("Température", sample.temperature))
                        .foregroundStyle(.orange)
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: 10.0...40.0)
                .frame(height: 140)

                Text("Humidité du sol (%)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.cyan)
                Chart(samples) { sample in
                    LineMark(x: .value("Heure", sample.date),
                             y: .value("Humidité", sample.humidity))
                        .foregroundStyle(.cyan)
                        .interpolationMethod(.catmullRom)
                }
                .chartYScale(domain: 0.0...100.0)
                .frame(height: 140)
            }
        }
    }
}

// MARK: - Pied de page technique

struct FooterInfo: View {
    let state: SerreState
    let lastUpdate: Date?

    var body: some View {
        VStack(spacing: 4) {
            Text("ADC : TMP235 \(state.temperatureMillivolts) mV • sol \(state.moistureMillivolts) mV")
            Text("ESP32 en marche depuis \(SerreFormat.uptime(state.uptimeSeconds))")
            if let lastUpdate {
                Text("Dernière trame : \(lastUpdate.formatted(date: .omitted, time: .standard))")
            }
        }
        .font(.caption2.monospacedDigit())
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity)
    }
}
