import SwiftUI
import UIKit

struct RemoteView: View {
    @ObservedObject var model: RemoteModel
    var body: some View {
        ZStack {
            Color.ground.ignoresSafeArea()
            if model.phase == .ready { Controls(model: model) } else { Connecting(model: model) }
        }.foregroundStyle(Color.ink)
    }
}

private struct Connecting: View {
    @ObservedObject var model: RemoteModel
    var body: some View {
        VStack(spacing: 14) {
            Text(title).font(.title2.weight(.semibold)); Text(detail).foregroundStyle(Color.quiet)
            switch model.phase {
            case .searching, .connecting: ProgressView().padding(.top, 8)
            case .notFound: Button("Try again") { model.connect() }.buttonStyle(Key()).frame(width: 200).padding(.top, 8)
            case .refused, .wrongTV: Button("Connect again") { model.startOver() }.buttonStyle(Key()).frame(width: 200).padding(.top, 8)
            default: EmptyView()
            }
        }.multilineTextAlignment(.center).padding(32)
    }
    private var title: String {
        switch model.phase {
        case .searching: "Looking for your TV"; case .connecting: "Connecting"; case .approve: "Allow it on the TV"
        case .refused: "Not allowed yet"; case .wrongTV: "This is a different TV"; default: "Can't reach the TV"
        }
    }
    private var detail: String {
        switch model.phase {
        case .approve: "Choose Yes with the TV's own remote. You only do this once."
        case .refused: "The TV didn't get a Yes. Connect again, then choose Yes on the TV."
        case .wrongTV: "It isn't the TV you approved before. Connect again only if you changed or reset your TV."
        case .notFound: "Check the TV is on and this iPhone is on your home Wi-Fi. If the TV is fully off, turn it on with its own remote. Also check that Local Network is allowed for this app in Settings."
        default: "Make sure the TV is on."
        }
    }
}

private struct Controls: View {
    @ObservedObject var model: RemoteModel
    @State private var askOff = false
    @State private var reopen = 0
    var body: some View {
        VStack(spacing: 12) {
            HStack(spacing: 12) {
                HoldKey(title: "Power", lit: !model.screenOn, tap: model.power) { askOff = true }
                Button("Touchpad") { model.touchpad.toggle() }.buttonStyle(Key(lit: model.touchpad)).accessibilityAddTraits(model.touchpad ? .isSelected : [])
            }
            HStack(spacing: 12) { Button("Back") { press(.back) }.buttonStyle(Key()); Button("Home") { press(.home) }.buttonStyle(Key()) }
            HStack(spacing: 12) { repeating("Vol −", .volumeDown, "Volume down"); repeating("Vol +", .volumeUp, "Volume up") }
            VStack(spacing: 8) {
                arrow("chevron.up", .up, "Up")
                HStack(spacing: 8) { arrow("chevron.left", .left, "Left"); arrow("chevron.down", .down, "Down"); arrow("chevron.right", .right, "Right") }
            }
            Pad(model: model).overlay(alignment: .topTrailing) { if model.typing { Button("Keyboard") { reopen += 1 }.buttonStyle(Key(height: 44)).frame(width: 120).padding(10) } }
        }
        .padding(.horizontal, 18).padding(.vertical, 10)
        .background(KeyboardBridge(model: model, reopen: reopen).frame(width: 1, height: 1).opacity(0.01).accessibilityHidden(true))
        .ignoresSafeArea(.keyboard)
        .confirmationDialog("Turn the TV fully off?", isPresented: $askOff, titleVisibility: .visible) {
            Button("Turn off", role: .destructive) { model.tv.powerOff() }
        } message: { Text("You'll need the TV's own remote to turn it on again.") }
    }
    private func press(_ b: TVLink.Button) { UIImpactFeedbackGenerator(style: .light).impactOccurred(); model.tv.press(b) }
    private func repeating(_ t: String, _ b: TVLink.Button, _ label: String) -> some View {
        Button(t) { press(b) }.buttonStyle(Key()).buttonRepeatBehavior(.enabled).accessibilityLabel(label)
    }
    private func arrow(_ icon: String, _ b: TVLink.Button, _ label: String) -> some View {
        Button { press(b) } label: { Image(systemName: icon).font(.body.weight(.semibold)) }.buttonStyle(Key(height: 48)).buttonRepeatBehavior(.enabled).frame(width: 72).accessibilityLabel(label)
    }
}

/// Hold and move the phone to point, or slide a finger in touchpad mode. A tap selects.
private struct Pad: View {
    @ObservedObject var model: RemoteModel
    @State private var began: Date?
    @State private var start = Date.distantPast
    @State private var last = CGSize.zero
    @State private var travelled = 0.0
    @GestureState private var held = false // also resets when iOS takes the touch away
    var body: some View {
        RoundedRectangle(cornerRadius: 26).fill(held ? Color.keyDown : Color.pad)
            .overlay { Text(!model.screenOn ? "Screen is off\nPress Power to turn it on" : model.touchpad ? "Slide to point\nTap to select" : "Hold and move to point\nTap to select").multilineTextAlignment(.center).foregroundStyle(Color.quiet).allowsHitTesting(false) }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).updating($held) { _, s, _ in s = true }.onChanged { g in
                if began == nil { let t = Date.now; began = t; start = t; last = .zero; travelled = 0
                    if !model.touchpad { DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { if began == t && !model.touchpad { model.point(true) } } } }
                let dx = g.translation.width - last.width, dy = g.translation.height - last.height; last = g.translation; travelled = max(travelled, hypot(g.translation.width, g.translation.height))
                if model.touchpad && travelled > 8 { let k = 2.2 + min(2.5, (abs(dx) + abs(dy)) / 8); model.tv.move(dx: Int((dx * k).rounded()), dy: Int((dy * k).rounded())) }
            }.onEnded { _ in
                let quick = Date.now.timeIntervalSince(start) < 0.2
                began = nil; model.point(false)
                if quick && travelled <= (model.touchpad ? 8 : 12) { UIImpactFeedbackGenerator(style: .medium).impactOccurred(); model.tv.click() }
            })
            .onChange(of: held) { _, now in if !now { began = nil; model.point(false) } }
            .onDisappear { began = nil; model.point(false) }
            .accessibilityElement().accessibilityLabel("Pointer area").accessibilityAddTraits(.isButton).accessibilityAction { model.tv.click() }
    }
}

/// Opens the iPhone keyboard while a text box is active on the TV and passes on each change.
private struct KeyboardBridge: UIViewRepresentable {
    @ObservedObject var model: RemoteModel
    var reopen: Int // changes when the Keyboard button is pressed after Done
    func makeCoordinator() -> C { C(model) }
    func makeUIView(context: Context) -> UITextField {
        let f = UITextField(); f.delegate = context.coordinator; f.autocorrectionType = .no; f.autocapitalizationType = .none; f.spellCheckingType = .no; f.smartQuotesType = .no; f.smartDashesType = .no; f.keyboardAppearance = .dark; f.returnKeyType = .go
        f.addTarget(context.coordinator, action: #selector(C.changed(_:)), for: .editingChanged)
        let bar = UIToolbar(frame: CGRect(x: 0, y: 0, width: 320, height: 44))
        bar.items = [.flexibleSpace(), UIBarButtonItem(systemItem: .done, primaryAction: UIAction { [weak f] _ in f?.resignFirstResponder() })]
        f.inputAccessoryView = bar; f.text = C.filler; return f
    }
    func updateUIView(_ f: UITextField, context: Context) {
        let want = model.typing
        if reopen != context.coordinator.reopened { context.coordinator.reopened = reopen; DispatchQueue.main.async { f.becomeFirstResponder() } }
        if want != context.coordinator.shown { context.coordinator.shown = want; DispatchQueue.main.async { if want { context.coordinator.sent = ""; f.text = C.filler; f.becomeFirstResponder() } else { f.resignFirstResponder() } } }
    }
    final class C: NSObject, UITextFieldDelegate {
        static let filler = "\u{200B}" // keeps the delete key working while the field looks empty
        let model: RemoteModel; var shown = false, sent = "", reopened = 0
        init(_ m: RemoteModel) { model = m }
        /// Sends only what changed, so corrections and dictation arrive right.
        @objc func changed(_ f: UITextField) {
            guard f.markedTextRange == nil else { return }
            let raw = f.text ?? "", new = raw.replacingOccurrences(of: C.filler, with: "", options: .literal)
            if !raw.hasPrefix(C.filler) {
                f.text = C.filler + new
                if new.isEmpty { model.tv.erase(max(1, sent.count)); sent = ""; return }
            }
            let c = textChange(from: sent, to: new)
            if c.erase > 0 { model.tv.erase(c.erase) }
            if !c.type.isEmpty { model.tv.type(c.type) }
            sent = new
        }
        func textFieldShouldReturn(_ f: UITextField) -> Bool { model.tv.enter(); return false }
    }
}

private struct Key: ButtonStyle {
    var lit = false, height = 52.0
    func makeBody(configuration c: Configuration) -> some View {
        c.label.frame(maxWidth: .infinity).frame(height: height).foregroundStyle(lit ? Color.ground : Color.ink)
            .background(lit ? Color.remoteAccent : c.isPressed ? Color.keyDown : Color.key, in: RoundedRectangle(cornerRadius: 16)).contentShape(Rectangle())
    }
}
/// A key with a second action when held.
private struct HoldKey: View {
    let title: String, lit: Bool, tap: () -> Void, hold: () -> Void
    @State private var down = false
    var body: some View {
        Text(title).frame(maxWidth: .infinity).frame(height: 52).foregroundStyle(lit ? Color.ground : Color.ink)
            .background(lit ? Color.remoteAccent : down ? Color.keyDown : Color.key, in: RoundedRectangle(cornerRadius: 16)).contentShape(Rectangle())
            .onTapGesture { UIImpactFeedbackGenerator(style: .light).impactOccurred(); tap() }
            .onLongPressGesture(minimumDuration: 0.7) { UIImpactFeedbackGenerator(style: .heavy).impactOccurred(); hold() } onPressingChanged: { down = $0 }
            .accessibilityElement().accessibilityLabel(title).accessibilityAddTraits(.isButton).accessibilityAction { tap() }.accessibilityAction(named: "Turn fully off") { hold() }
    }
}
private extension Color {
    static let ground = Color(red: 0.05, green: 0.07, blue: 0.086), pad = Color(red: 0.078, green: 0.11, blue: 0.133), key = Color(red: 0.106, green: 0.141, blue: 0.169), keyDown = Color(red: 0.2, green: 0.263, blue: 0.306)
    static let ink = Color(red: 0.902, green: 0.929, blue: 0.949), quiet = Color(red: 0.624, green: 0.69, blue: 0.737), remoteAccent = Color(red: 0.486, green: 0.769, blue: 0.961)
}
