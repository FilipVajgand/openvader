import SwiftUI
import VaderKit

struct TriggersView: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ProfileDraft

    var body: some View {
        Page(title: localized("Triggers"),
             subtitle: localized("Shorten the physical travel of LT and RT. Games still see the full 0–100 % range, so a short window works like a hair trigger.")) {
            HStack(alignment: .top, spacing: 18) {
                ForEach(Side.allCases) { side in
                    TriggerEditor(
                        side: side,
                        travel: Binding(get: { draft.mapping.trigger(side) }, set: { draft.mapping.setTrigger($0, side) }),
                        live: side == .left ? model.input.leftTrigger : model.input.rightTrigger)
                }
            }
            TriggerMotorEditor(draft: $draft)
        }
        .listensToInput()
    }
}

struct TriggerEditor: View {
    var side: Side
    @Binding var travel: TriggerTravel
    var live: Double

    var body: some View {
        Card(localized("\(displayLabel(side.title)) trigger (\(String(describing: side == .left ? "LT" : "RT")))"), symbol: side == .left ? "l2.button.roundedtop.horizontal" : "r2.button.roundedtop.horizontal") {
            Picker(selection: Binding(get: {
                travel == .full ? 0 : (travel == .hairTrigger ? 1 : 2)
            }, set: { v in
                if v == 0 { travel = .full } else if v == 1 { travel = .hairTrigger }
            })) {
                Text(localized("Full travel")).tag(0)
                Text(localized("Hair trigger")).tag(1)
                Text(localized("Custom")).tag(2)
            } label: {
                Text(localized("Preset")).fixedSize()
            }
            .pickerStyle(.segmented)

            VStack(alignment: .leading, spacing: 4) {
                // The controller reports the trigger after its saved window, i.e. what games receive.
                Text(localized("Live output: \(String(describing: Int(live * 100))) %")).font(.caption).foregroundStyle(.secondary)
                LevelBar(value: live, height: 14)
            }
            ValueSlider(title: localized("Starts responding at"), value: Binding(
                get: { travel.start }, set: { travel.start = min($0, travel.end) }), range: 0...255,
                format: { "\(Int(Double($0) / 2.55)) %" })
            ValueSlider(title: localized("Full press at"), value: Binding(
                get: { travel.end }, set: { travel.end = max($0, travel.start) }), range: 0...255,
                format: { "\(Int(Double($0) / 2.55)) %" })
            Text(localized("Only matters with the trigger switch on the back set to travel; in click mode the trigger acts as a button. The controller stretches this part of the pull over the full range, so games still get 0–100 %. The live bar shows that output, using the window saved on the controller."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct TriggerMotorEditor: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ProfileDraft

    var body: some View {
        let v = Binding(get: { draft.mapping.triggerVibration }, set: { draft.mapping.triggerVibration = $0 })
        Card(localized("Trigger vibration"), symbol: "waveform") {
            Toggle(localized("Vibrate the triggers with game rumble"), isOn: v.enabled)
            Text(localized("A trigger joins in only while you're pulling it. That works over the cable; over Bluetooth the triggers stay still, and the receiver hasn't been tried."))
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            if v.wrappedValue.enabled {
                ValueSlider(title: localized("Strength"), value: Binding(
                    get: { v.wrappedValue.left.scale },
                    set: { s in v.wrappedValue.left.scale = s; v.wrappedValue.right.scale = s }),
                    range: 1...100, unit: " %", help: localized("Applies to both triggers, as in Flydigi's app."))
                ValueSlider(title: localized("Ignore rumble weaker than"), value: Binding(
                    get: { v.wrappedValue.left.filter },
                    set: { f in v.wrappedValue.left.filter = f; v.wrappedValue.right.filter = f }),
                    range: 0...100)
            }
            HStack {
                Spacer()
                Button(localized("Test")) { model.rumble(gripLeft: 0, gripRight: 0, triggerLeft: 180, triggerRight: 180) }
            }
        }
    }
}

struct GyroView: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ProfileDraft

    var body: some View {
        let g = Binding(get: { draft.mapping.gyro }, set: { draft.mapping.gyro = $0 })
        Page(title: localized("Gyro aiming"),
             subtitle: localized("The controller turns its motion sensor into stick movement by itself, so gyro aiming works in any game, including over Bluetooth and on a Mac, with nothing running in the background.")) {
            HStack(alignment: .top, spacing: 18) {
                Card(localized("Motion control"), symbol: "gyroscope") {
                    Picker(localized("Drive"), selection: Binding(get: { g.wrappedValue.target }, set: { t in
                        if t == .mouse {
                            draft.setGyroMouse(draft.host.gyro ?? GyroMouseSettings())
                        } else {
                            if draft.host.gyro != nil { draft.setGyroMouse(nil) }
                            g.wrappedValue.target = t
                        }
                    })) {
                        Text(localized("Off")).tag(GyroSettings.Target.off)
                        Text(localized("Left stick")).tag(GyroSettings.Target.leftStick)
                        Text(localized("Right stick")).tag(GyroSettings.Target.rightStick)
                        Text(localized("Mouse (Mac)")).tag(GyroSettings.Target.mouse)
                    }
                    .pickerStyle(.segmented)
                    if g.wrappedValue.target == .mouse {
                        GyroMouseEditor(settings: Binding(
                            get: { draft.host.gyro ?? GyroMouseSettings() }, set: { draft.setGyroMouse($0) }))
                    } else if g.wrappedValue.target != .off {
                        KeyPicker(title: localized("Activate with"), key: g.enableKey, choices: ControllerKey.gyroEnableKeys)
                        Picker(localized("Activation"), selection: g.activation) {
                            ForEach(GyroSettings.Activation.allCases, id: \.self) { Text(displayLabel($0.title)).tag($0) }
                        }
                        .pickerStyle(.segmented)
                        if g.wrappedValue.activation == .hold {
                            KeyPicker(title: localized("Also with"), key: g.secondKey, choices: ControllerKey.gyroEnableKeys)
                        }
                        ValueSlider(title: localized("Sensitivity"), value: g.sensitivity, range: 0...100)
                        ValueSlider(title: localized("Dead zone"), value: g.deadZone, range: 0...100,
                                    help: localized("Ignores small hand tremor."))
                        Text(localized("Tip: aiming with the right stick while holding LT is the classic shooter setup. When you let go of the key, the stick can stay where the gyro left it until you move it again."))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Card(localized("Live motion"), symbol: "move.3d") {
                    MotionReadout(gyro: model.input.gyro, accel: model.input.accel)
                }
                .frame(width: 300)
            }
        }
        .listensToInput()
    }
}

struct GyroMouseEditor: View {
    @Binding var settings: GyroMouseSettings

    var body: some View {
        Text(localized("Tilt and turn the controller to move the Mac's pointer. Runs in OpenVader while the controller is on the receiver or cable."))
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        KeyPicker(title: localized("Activate with"), key: $settings.enableKey, choices: ControllerKey.gyroEnableKeys)
            .help(localized("None keeps the gyro pointer on all the time"))
        if settings.enableKey != nil {
            Picker(localized("Activation"), selection: $settings.activation) {
                ForEach(GyroSettings.Activation.allCases, id: \.self) { Text(displayLabel($0.title)).tag($0) }
            }
            .pickerStyle(.segmented)
        }
        Picker(localized("Left/right from"), selection: $settings.turnAxis) {
            ForEach(GyroTurnAxis.allCases) { Text(displayLabel($0.title)).tag($0) }
        }
        .pickerStyle(.segmented)
        Text(localized("Turning is rotating the controller flat, as if looking around; leaning is tilting it sideways like a steering wheel."))
            .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        ValueSlider(title: localized("Sensitivity"), value: $settings.sensitivity, range: 1...100)
        HStack {
            Toggle(localized("Invert horizontal"), isOn: $settings.invertX)
            Toggle(localized("Invert vertical"), isOn: $settings.invertY)
        }
    }
}

struct MotionReadout: View {
    var gyro: SIMD3<Double>
    var accel: SIMD3<Double>

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(localized("Rotation (°/s)")).font(.caption.weight(.semibold))
            axis("X", gyro.x / 500)
            axis("Y", gyro.y / 500)
            axis("Z", gyro.z / 500)
            Text(String(format: "%+.0f  %+.0f  %+.0f", gyro.x, gyro.y, gyro.z)).font(.caption).monospacedDigit()
            Text(localized("Acceleration (g)")).font(.caption.weight(.semibold)).padding(.top, 6)
            axis("X", accel.x / 2)
            axis("Y", accel.y / 2)
            axis("Z", accel.z / 2)
            Text(String(format: "%+.2f  %+.2f  %+.2f", accel.x, accel.y, accel.z)).font(.caption).monospacedDigit()
        }
    }

    private func axis(_ label: String, _ v: Double) -> some View {
        HStack {
            Text(label).font(.caption).frame(width: 14)
            GeometryReader { geo in
                let half = geo.size.width / 2
                ZStack(alignment: .leading) {
                    Capsule().fill(.quaternary)
                    Rectangle().fill(Color.accentColor)
                        .frame(width: half * min(1, abs(v)))
                        .offset(x: v >= 0 ? half : half - half * min(1, abs(v)))
                }
                .clipShape(Capsule())
            }
            .frame(height: 8)
        }
    }
}

struct VibrationView: View {
    @Environment(AppModel.self) private var model
    @Binding var draft: ProfileDraft

    var body: some View {
        let v = Binding(get: { draft.mapping.gripVibration }, set: { draft.mapping.gripVibration = $0 })
        Page(title: localized("Vibration"),
             subtitle: localized("The controller squeezes game rumble into the window you set for each grip motor.")) {
            Card(localized("Grip motors"), symbol: "waveform.path") {
                Toggle(localized("Rumble"), isOn: v.enabled)
                if v.wrappedValue.enabled {
                    HStack(alignment: .top, spacing: 24) {
                        motor(localized("Left (heavy)"), v.left)
                        motor(localized("Right (light)"), v.right)
                    }
                }
            }
            Card(localized("Test"), symbol: "play.circle") {
                HStack {
                    Button(localized("Left")) { model.rumble(gripLeft: 200, gripRight: 0) }
                    Button(localized("Right")) { model.rumble(gripLeft: 0, gripRight: 200) }
                    Button(localized("Both")) { model.rumble(gripLeft: 200, gripRight: 200) }
                    Button(localized("Triggers")) { model.rumble(gripLeft: 0, gripRight: 0, triggerLeft: 200, triggerRight: 200) }
                    Button(localized("Everything")) { model.rumble(gripLeft: 255, gripRight: 255, triggerLeft: 255, triggerRight: 255) }
                }
                Text(localized("Tests drive the motors directly. Saved settings shape the rumble games send."))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    private func motor(_ title: String, _ m: Binding<GripVibration.Motor>) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(title, isOn: m.enabled).font(.subheadline.weight(.semibold))
            if m.wrappedValue.enabled {
                ValueSlider(title: localized("Weakest"), value: Binding(
                    get: { m.wrappedValue.minimum }, set: { m.wrappedValue.minimum = min($0, m.wrappedValue.maximum) }),
                    range: 0...255, format: { "\(Int(Double($0) / 2.55)) %" })
                ValueSlider(title: localized("Strongest"), value: Binding(
                    get: { m.wrappedValue.maximum }, set: { m.wrappedValue.maximum = max($0, m.wrappedValue.minimum) }),
                    range: 0...255, format: { "\(Int(Double($0) / 2.55)) %" })
                ValueSlider(title: localized("Gain"), value: m.scale, range: 0...100,
                            help: localized("Factory setting is 50."))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
