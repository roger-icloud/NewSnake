import UIKit
import SwiftUI

class KeyboardResponder: UIViewController {
    weak var keyboardController: KeyboardController?
    override var canBecomeFirstResponder: Bool { true }

    private func keyString(from press: UIPress) -> String {
        guard let key = press.key else { return "" }
        if key.keyCode == .keyboardUpArrow    { return "↑" }
        if key.keyCode == .keyboardDownArrow  { return "↓" }
        if key.keyCode == .keyboardLeftArrow  { return "←" }
        if key.keyCode == .keyboardRightArrow { return "→" }
        return key.characters
    }

    override func pressesBegan(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for press in presses {
            let k = keyString(from: press)
            if !k.isEmpty { keyboardController?.handleKeyPress(k) }
        }
    }

    override func pressesEnded(_ presses: Set<UIPress>, with event: UIPressesEvent?) {
        for press in presses {
            let k = keyString(from: press)
            if !k.isEmpty { keyboardController?.handleKeyRelease(k) }
        }
    }
}

struct KeyboardResponderView: UIViewControllerRepresentable {
    let keyboardController: KeyboardController
    func makeUIViewController(context: Context) -> UIViewController {
        let r = KeyboardResponder()
        r.keyboardController = keyboardController
        return r
    }
    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
