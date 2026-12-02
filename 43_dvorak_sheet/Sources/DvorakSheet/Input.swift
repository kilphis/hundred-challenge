import SwiftUI
import AppKit

// 物理キーの押下と Shift を見張る。窓が前面のときだけ効く。
@MainActor final class KeyState: ObservableObject {
    @Published var shift = false
    @Published var down: Set<Int> = []
    @Published var last: Int? = nil          // 最後に押したキー
    @Published var lastShift = false
    @Published var focus: String? = nil      // 早見の帯でマウスを乗せた字
    private var monitor: Any?

    func start() {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] e in
            guard let self else { return e }
            switch e.type {
            case .flagsChanged:
                let on = e.modifierFlags.contains(.shift)
                if on != self.shift { withAnimation(.spring(response: 0.32, dampingFraction: 0.72)) { self.shift = on } }
                let code = Int(e.keyCode)
                if self.down.contains(code) { self.down.remove(code) } else { self.down.insert(code) }
                if !on { self.down.subtract(shiftCodes) }
                return e
            case .keyDown:
                if e.modifierFlags.contains(.command) { return e }   // ⌘Q などは通す
                let code = Int(e.keyCode)
                withAnimation(.spring(response: 0.18, dampingFraction: 0.6)) { self.down.insert(code) }
                withAnimation(.spring(response: 0.35, dampingFraction: 0.75)) {
                    self.last = code; self.lastShift = e.modifierFlags.contains(.shift)
                }
                return nil                                            // 打っても音を鳴らさない
            case .keyUp:
                withAnimation(.spring(response: 0.3, dampingFraction: 0.7)) { _ = self.down.remove(Int(e.keyCode)) }
                return nil
            default: return e
            }
        }
    }
}
