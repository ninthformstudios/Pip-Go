import SwiftUI

/// Pip-Boy dial for a selectable menu: one Crown detent moves the green highlight exactly one item.
///
/// - The tick is the system's own Crown haptic (`isHapticFeedbackEnabled`), so it follows the wearer's
///   Crown Haptics setting and plays no sound. Nothing here calls `WKInterfaceDevice.play`.
/// - The dial is a plain index. Restoring a saved selection, a list change or a redraw moves the dial
///   programmatically, which never produces a tick; only a real Crown turn does.
/// - `isContinuous: false`: turning past the first or last item stops there with no extra tick.
/// - Ownership: the menu takes Crown focus only while it is the active screen's selectable list, TAB mode is
///   off and there is more than one item. Otherwise the Crown keeps its normal job (scrolling, or tabs).
struct PipGoCrownMenu<ID: Hashable>: ViewModifier {
    let ids: [ID]
    @Binding var selection: ID?
    var active = true
    @AppStorage("pipgo.crown.tabs") private var crownTabs = false
    @FocusState private var focused: Bool
    @State private var dial = 0.0

    private var owns: Bool { active && !crownTabs && ids.count > 1 }
    private var index: Int { ids.firstIndex { $0 == selection } ?? 0 }

    func body(content: Content) -> some View {
        content
            .focusable(owns)
            .focused($focused)
            .focusEffectDisabled()                  // the green row highlight is the focus indicator
            .digitalCrownRotation($dial, from: 0, through: Double(max(ids.count - 1, 0)), by: 1,
                                  sensitivity: .low, isContinuous: false, isHapticFeedbackEnabled: owns)
            .onChange(of: dial) { _, value in
                guard owns else { return }
                let i = min(max(Int(value.rounded()), 0), ids.count - 1)
                if ids[i] != selection { selection = ids[i] }   // reversal moves back as soon as it crosses half a step
            }
            .onChange(of: selection, initial: true) { _, _ in syncDial() }
            .onChange(of: ids) { _, _ in syncDial() }
            .onChange(of: owns, initial: true) { _, own in focused = own }
            .onAppear { if owns { focused = true } }          // returning to this screen gives the dial back
    }

    private func syncDial() {
        let target = Double(index)
        if dial.rounded() != target { dial = target }
    }
}

extension View {
    /// See `PipGoCrownMenu`.
    func pipGoCrownMenu<ID: Hashable>(_ ids: [ID], selection: Binding<ID?>, active: Bool = true) -> some View {
        modifier(PipGoCrownMenu(ids: ids, selection: selection, active: active))
    }
}
