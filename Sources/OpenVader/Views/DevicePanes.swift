import AppKit
import SwiftUI
import UniformTypeIdentifiers
import VaderKit

struct LiveTestView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let s = model.input
        Page(title: localized("Live test"),
             subtitle: localized("Raw input straight from the controller, before any mapping. Use it to check every button, stick drift and the motion sensor.")) {
            HStack(alignment: .top, spacing: 18) {
                Card(localized("Controller"), symbol: "gamecontroller") {
                    ControllerDiagram(pressed: s.buttons, leftStick: s.leftStick, rightStick: s.rightStick,
                                      leftTrigger: s.leftTrigger, rightTrigger: s.rightTrigger)
                        .frame(minHeight: 320)
                    Text(s.buttons.isEmpty ? localized("Press any button") : localized("Pressed: ") + ControllerKey.allCases.filter { s.buttons.contains($0) }.map { displayLabel($0.name) }.joined(separator: ", "))
                        .foregroundStyle(.secondary)
                    if !s.unknownBits.isEmpty {
                        Text(localized("Unknown input bits: ") + s.unknownBits.map { String(format: displayLabel("byte %d: 0x%02X"), $0.key, $0.value) }.joined(separator: ", "))
                            .font(.caption).foregroundStyle(.orange)
                    }
                }
                VStack(spacing: 18) {
                    Card(localized("Sticks"), symbol: "dot.circle.and.hand.point.up.left.fill") {
                        HStack(spacing: 18) {
                            VStack {
                                StickDot(value: s.leftStick).frame(width: 110, height: 110)
                                Text(String(format: "%+.3f  %+.3f", s.leftStick.x, s.leftStick.y)).font(.caption).monospacedDigit()
                            }
                            VStack {
                                StickDot(value: s.rightStick).frame(width: 110, height: 110)
                                Text(String(format: "%+.3f  %+.3f", s.rightStick.x, s.rightStick.y)).font(.caption).monospacedDigit()
                            }
                        }
                        HStack {
                            Text("LT").font(.caption); LevelBar(value: s.leftTrigger)
                            Text("RT").font(.caption); LevelBar(value: s.rightTrigger)
                        }
                    }
                    Card(localized("Motion"), symbol: "gyroscope") {
                        MotionReadout(gyro: s.gyro, accel: s.accel)
                    }
                    CircularityTest(left: s.leftStick, right: s.rightStick)
                    Card(localized("Rumble"), symbol: "waveform.path") {
                        HStack {
                            Button(localized("Grips")) { model.rumble(gripLeft: 200, gripRight: 200) }
                            Button(localized("Triggers")) { model.rumble(gripLeft: 0, gripRight: 0, triggerLeft: 200, triggerRight: 200) }
                        }
                    }
                    Text(localized("\(String(describing: model.inputRate)) reports/s")).font(.caption).foregroundStyle(.secondary).monospacedDigit()
                }
                .frame(width: 300)
            }
        }
        .listensToInput()
    }
}

struct ControllerSettingsView: View {
    @Environment(AppModel.self) private var model
    @State private var confirmSwitch = false
    @State private var nameDraft: String?

    var body: some View {
        Page(title: localized("Controller"),
             subtitle: localized("Settings that apply to the whole controller, whichever profile is running.")) {
            if let info = model.info {
                Card(localized("About"), symbol: "info.circle") {
                    Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 6) {
                        row(localized("Model"), localized("\(info.modelName) (type \(String(describing: info.deviceType)))"))
                        GridRow {
                            Text(localized("Name")).foregroundStyle(.secondary)
                            HStack {
                                TextField(localized("No name"), text: Binding(
                                    get: { nameDraft ?? model.nickname ?? "" }, set: { nameDraft = $0 }))
                                    .textFieldStyle(.roundedBorder)
                                    .frame(width: 200)
                                    .onSubmit(saveName)
                                if let n = nameDraft, n != (model.nickname ?? "") {
                                    Button(localized("Rename"), action: saveName).disabled(n.trimmingCharacters(in: .whitespaces).isEmpty)
                                }
                            }
                        }
                        row(localized("Connection"), displayLabel(model.connectionKind.rawValue))
                        row(localized("Battery"), info.displayBattery)
                        row(localized("Firmware"), info.firmware)
                        row(localized("Receiver"), info.receiverFirmware)
                        row(localized("SI chip"), info.siFirmware)
                        row(localized("RF chip"), info.rfFirmware)
                        row(localized("Profile layout"), model.draft.map { $0.mapping.layoutDescription })
                        row("USB", String(format: "%04X:%04X", VaderUSB.vendorID, model.productID))
                    }
                }
                FirmwareCard()
            }

            if let hw = model.hardware {
                Card(localized("Power"), symbol: "powersleep") {
                    Picker(localized("Sleep after"), selection: Binding(get: { hw.sleepMinutes }, set: { model.setSleep($0) })) {
                        ForEach(HardwareStatus.sleepChoices, id: \.minutes) { Text(displayLabel($0.label)).tag($0.minutes) }
                        if !HardwareStatus.sleepChoices.contains(where: { $0.minutes == hw.sleepMinutes }) {
                            Text(localized("\(String(describing: hw.sleepMinutes)) minutes")).tag(hw.sleepMinutes)
                        }
                    }
                    .frame(maxWidth: 320)
                    .disabled(model.busy != nil)
                }

                if hw.precisionAdjustable || hw.sensitivityAdjustable {
                    Card(localized("Sticks"), symbol: "dot.circle.and.hand.point.up.left.fill") {
                        if hw.precisionAdjustable {
                            Picker(selection: Binding(get: { hw.joystickPrecision }, set: { model.setPrecision($0) })) {
                                ForEach(HardwareStatus.precisionChoices, id: \.code) { Text(displayLabel($0.label)).tag($0.code) }
                            } label: {
                                Text(localized("Precision")).fixedSize()
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 420)
                            Text(localized("The smallest step a stick reports to games. Higher is finer."))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if hw.sensitivityAdjustable {
                            Picker(selection: Binding(
                                get: { hw.joystickSensitivity }, set: { model.setSensitivity($0) })) {
                                ForEach(HardwareStatus.sensitivityChoices, id: \.value) { Text(displayLabel($0.label)).tag($0.value) }
                                if !HardwareStatus.sensitivityChoices.contains(where: { $0.value == hw.joystickSensitivity }) {
                                    Text(localized("Custom (\(String(describing: hw.joystickSensitivity)))")).tag(hw.joystickSensitivity)
                                }
                            } label: {
                                Text(localized("Center sensitivity")).fixedSize()
                            }
                            .pickerStyle(.segmented)
                            .frame(maxWidth: 420)
                            Text(localized("How eagerly the sticks respond around the center."))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    .disabled(model.busy != nil)
                }

                Card(localized("Features"), symbol: "switch.2") {
                    let features = DeviceFeature.allCases.filter { hw.supported.contains($0) && !$0.help.isEmpty }
                    if features.isEmpty { Text(localized("The controller reports no switchable features.")).foregroundStyle(.secondary) }
                    ForEach(features) { f in
                        let blocked = f.requires.map { !hw.enabled.contains($0) } ?? false
                        Toggle(isOn: Binding(get: { hw.enabled.contains(f) && !blocked }, set: { model.setFeature(f, $0) })) {
                            VStack(alignment: .leading) {
                                Text(displayLabel(f.title))
                                Text(displayLabel(f.help)).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        .disabled(model.busy != nil || blocked)
                    }
                }
            }

            if let report = model.dataReport {
                Card(localized("Steam and SDL games"), symbol: "arrow.triangle.branch") {
                    Toggle(isOn: Binding(get: { report.thirdPartyControl }, set: { model.setThirdParty($0) })) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(localized("Allow apps to take over the controller"))
                            Text(localized("Lets Steam and games built on SDL 3 read the controller directly over USB, with paddles, extra buttons and gyro. On a Mac the receiver does not show up as a normal gamepad, so this is how those games see it at all. While one of those apps is open, even in the background, it does the mapping and the controller's own profile is set aside."))
                                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .disabled(model.busy != nil || (model.info?.firmwareNumbers ?? []).lexicographicallyPrecedes([7, 1, 4, 1]))
                    if (model.info?.firmwareNumbers ?? []).lexicographicallyPrecedes([7, 1, 4, 1]) {
                        Text(localized("Needs firmware 7.1.4.1 or newer.")).font(.caption).foregroundStyle(.orange)
                    }
                    if !report.controlledBy.isEmpty {
                        Label(localized("Currently held by \(report.controlledBy)"), systemImage: "hand.raised").font(.caption)
                    }
                }
            }

            Card(localized("Nintendo Switch mode"), symbol: "rectangle.on.rectangle") {
                Text(localized("Each profile has its own Switch-mode copy, which can be written but not read back, and Switch mode plays the copy of the running profile. OpenVader refreshes it every time you save, with the face-button layout chosen under Buttons. Copy \(model.profileName(model.selectedProfile)) again here if it was changed with another app."))
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Spacer()
                    Button(localized("Refresh Switch Copy…")) { confirmSwitch = true }
                        .disabled(model.busy != nil || model.hasUnsavedChanges)
                }
                if model.hasUnsavedChanges {
                    Text(localized("Save your changes first.")).font(.caption).foregroundStyle(.secondary)
                }
            }
            .confirmationDialog(localized("Replace this profile's Switch-mode copy?"), isPresented: $confirmSwitch) {
                Button(localized("Copy \(model.profileName(model.selectedProfile))")) { model.copyToSwitchMode() }
            } message: {
                Text(localized("Mac keys on standard buttons are dropped because Switch mode cannot carry them. Extra buttons keep theirs."))
            }
        }
    }

    private func saveName() {
        guard let n = nameDraft?.trimmingCharacters(in: .whitespaces), !n.isEmpty, n != model.nickname else { return }
        model.setNickname(n)
        nameDraft = nil
    }

    @ViewBuilder
    private func row(_ label: String, _ value: String?) -> some View {
        if let value {
            GridRow {
                Text(label).foregroundStyle(.secondary)
                Text(value).textSelection(.enabled)
            }
        }
    }
}

struct FirmwareCard: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        Card(localized("Firmware updates"), symbol: "arrow.down.circle") {
            if let result = model.firmware {
                let updates = result.desktop.filter(\.isNewer)
                if updates.isEmpty {
                    Label(localized("Up to date for Flydigi's desktop app."), systemImage: "checkmark.seal.fill").foregroundStyle(.green)
                } else {
                    ForEach(updates) { c in
                        Label(localized("\(displayLabel(c.label)): \(String(describing: c.installed ?? displayLabel("none"))) → \(c.latest)\(String(describing: c.notes.isEmpty ? "" : " · \(c.notes)"))"),
                              systemImage: "arrow.up.circle.fill")
                    }
                    Text(localized("Install with Flydigi Space Station on Windows. OpenVader never flashes firmware, because a failed flash can brick the controller."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                if let web = result.webApp.first(where: { $0.chip == "main_chip" && $0.isNewer }) {
                    Divider()
                    Text(localized("Flydigi also offers firmware \(web.latest) for its new browser app, Space Station 5.0 (Chrome or Edge, works on a Mac). That firmware switches the controller to a newer config format that OpenVader cannot write yet, and needs reconfiguring."))
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Link(localized("Open Space Station 5.0"), destination: URL(string: "https://space_station.flydigi.com/")!).font(.caption)
                }
            } else if let error = model.firmwareError {
                Text(error).foregroundStyle(.orange)
            } else {
                Text(localized("Asks Flydigi's update service which firmware is current. Only the model and installed versions are sent."))
                    .font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                if model.checkingFirmware { ProgressView().controlSize(.small) }
                Button(model.firmware == nil ? localized("Check for Updates") : localized("Check Again")) { model.checkFirmware() }
                    .disabled(model.checkingFirmware)
            }
        }
    }
}

struct BackupFile: Identifiable, Hashable {
    var url: URL
    var date: Date
    var id: URL { url }
}

struct BackupsView: View {
    @Environment(AppModel.self) private var model
    @State private var files: [BackupFile] = []
    @State private var pending: (DeviceBackup, URL)?
    @State private var profileChoice = -1

    var body: some View {
        Page(title: localized("Backups"),
             subtitle: localized("OpenVader saves a full copy of all four profiles every time the controller connects. Restore any of them here.")) {
            Card(localized("Back up"), symbol: "externaldrive.badge.plus") {
                HStack {
                    Button(localized("Back Up Now")) { model.backupNow() }
                    Button(localized("Export…")) { export() }
                    Button(localized("Restore from File…")) { importFile() }
                    Spacer()
                    Button(localized("Show in Finder")) {
                        try? FileManager.default.createDirectory(at: DeviceBackup.defaultDirectory, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(DeviceBackup.defaultDirectory)
                    }
                }
                .disabled(model.busy != nil)
            }
            Card(localized("Saved backups"), symbol: "clock.arrow.circlepath") {
                if files.isEmpty { Text(localized("None yet.")).foregroundStyle(.secondary) }
                ForEach(files) { f in
                    HStack {
                        Image(systemName: f.url.lastPathComponent.hasPrefix("auto-") ? "clock" : "externaldrive")
                            .foregroundStyle(.secondary)
                        VStack(alignment: .leading) {
                            Text(f.date.formatted(date: .abbreviated, time: .standard))
                            Text(f.url.lastPathComponent).font(.caption).foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button(localized("Restore…")) { load(f.url) }.disabled(model.busy != nil)
                    }
                    Divider()
                }
            }
        }
        .onAppear(perform: refresh)
        .onChange(of: model.lastBackupURL) { refresh() }
        .onChange(of: model.busy) { refresh() }
        .sheet(isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } })) {
            if let (backup, url) = pending {
                RestoreSheet(backup: backup, url: url) { only in
                    pending = nil
                    model.restore(backup, only: only)
                } cancel: { pending = nil }
            }
        }
    }

    private func refresh() {
        let dir = DeviceBackup.defaultDirectory
        let urls = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        files = urls.filter { $0.pathExtension == "json" }.map { url in
            BackupFile(url: url, date: (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast)
        }
        .sorted { $0.date > $1.date }
    }

    private func load(_ url: URL) {
        do {
            pending = (try DeviceBackup.decode(Data(contentsOf: url)), url)
        } catch {
            model.errorMessage = localized("That file is not an OpenVader backup: \(displayError(error))")
        }
    }

    private func export() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Vader5Pro-backup.json"
        if panel.runModal() == .OK, let url = panel.url { model.backupNow(to: url) }
    }

    private func importFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        if panel.runModal() == .OK, let url = panel.url { load(url) }
    }
}

struct RestoreSheet: View {
    var backup: DeviceBackup
    var url: URL
    var restore: (Set<Int>?) -> Void
    var cancel: () -> Void
    @State private var choice = -1

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(localized("Restore backup")).font(.title2.weight(.semibold))
            Text(localized("\(backup.model), firmware \(String(describing: backup.firmware ?? "?")), saved \(String(describing: backup.created.formatted(date: .abbreviated, time: .shortened)))."))
                .foregroundStyle(.secondary)
            Picker(localized("Restore"), selection: $choice) {
                Text(localized("All four profiles")).tag(-1)
                ForEach(backup.profiles, id: \.index) { p in
                    Text(localized("Profile \(String(describing: p.index + 1))\(String(describing: p.name.isEmpty ? "" : " – \(p.name)"))")).tag(p.index)
                }
            }
            .pickerStyle(.radioGroup)
            Text(localized("The controller's current state is backed up first, so this can be undone."))
                .font(.caption).foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button(localized("Cancel"), role: .cancel, action: cancel)
                Button(localized("Restore")) { restore(choice < 0 ? nil : [choice]) }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 420)
    }
}

/// Roll each stick around its rim to see how round its range is.
struct CircularityTest: View {
    var left: SIMD2<Double>
    var right: SIMD2<Double>
    @State private var reach: [Side: [Double]] = [.left: Array(repeating: 0, count: 72), .right: Array(repeating: 0, count: 72)]

    var body: some View {
        Card(localized("Circularity test"), symbol: "circle.dashed", trailing: AnyView(Button(localized("Reset")) { clear() })) {
            Text(localized("Roll each stick slowly around its edge a few times.")).font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 16) {
                ForEach(Side.allCases) { side in
                    let r = reach[side] ?? []
                    VStack(spacing: 4) {
                        Plot(reach: r).frame(width: 110, height: 110)
                        Text(summary(r)).font(.caption).monospacedDigit().foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onChange(of: left) { _, v in record(v, .left) }
        .onChange(of: right) { _, v in record(v, .right) }
    }

    private func record(_ v: SIMD2<Double>, _ side: Side) {
        let mag = (v.x * v.x + v.y * v.y).squareRoot()
        guard mag > 0.5 else { return }
        var angle = atan2(v.y, v.x)
        if angle < 0 { angle += 2 * .pi }
        let bucket = min(71, Int(angle / (2 * .pi) * 72))
        if mag > reach[side]![bucket] { reach[side]![bucket] = mag }
    }

    private func clear() {
        reach = [.left: Array(repeating: 0, count: 72), .right: Array(repeating: 0, count: 72)]
    }

    private func summary(_ r: [Double]) -> String {
        let filled = r.filter { $0 > 0 }
        guard !filled.isEmpty else { return localized("No data yet") }
        let error = filled.map { abs($0 - 1) }.reduce(0, +) / Double(filled.count)
        return String(format: displayLabel("%d%% covered · avg error %.1f%%"), filled.count * 100 / r.count, error * 100)
    }

    struct Plot: View {
        var reach: [Double]

        var body: some View {
            Canvas { ctx, size in
                let c = CGPoint(x: size.width / 2, y: size.height / 2)
                let radius = min(size.width, size.height) / 2 * 0.8
                ctx.stroke(Path(ellipseIn: CGRect(x: c.x - radius, y: c.y - radius, width: 2 * radius, height: 2 * radius)),
                           with: .color(.secondary.opacity(0.5)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                var path = Path()
                var started = false
                for (i, r) in reach.enumerated() where r > 0 {
                    let a = (Double(i) + 0.5) / Double(reach.count) * 2 * .pi
                    let p = CGPoint(x: c.x + cos(a) * r * radius, y: c.y - sin(a) * r * radius)
                    if started { path.addLine(to: p) } else { path.move(to: p); started = true }
                }
                if started { path.closeSubpath() }
                ctx.stroke(path, with: .color(.accentColor), lineWidth: 2)
            }
            .background(Circle().fill(.quaternary.opacity(0.5)))
        }
    }
}
