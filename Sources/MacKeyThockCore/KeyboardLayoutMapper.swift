import Foundation

/// Maps macOS virtual hardware key codes to sound categories, W3C codes, stereo pan positions, and display labels.
public struct KeyboardLayoutMapper: Sendable {
    public static func soundClass(for keyCode: UInt16) -> KeySoundClass {
        switch keyCode {
        case 49:
            return .space
        case 36, 76:
            return .returnKey
        case 51, 117:
            return .backspace
        case 54, 55, 56, 57, 58, 59, 60, 61, 62, 63:
            return .modifier
        default:
            return .alpha
        }
    }

    /// Maps macOS CGKeyCode to W3C `KeyboardEvent.code` used in Mechvibes sound pack manifests.
    public static func w3cCode(for keyCode: UInt16) -> String {
        w3cCodeTable[keyCode] ?? "KeyA"
    }

    /// Returns stereo pan in `[-0.38, +0.38]` based on physical horizontal key position.
    public static func stereoPan(for keyCode: UInt16) -> Float {
        keyPanTable[keyCode] ?? 0.0
    }

    /// Returns a compact human-readable label for displaying the most recently pressed key.
    public static func displayKeyName(for keyCode: UInt16) -> String {
        let code = w3cCode(for: keyCode)
        if code.hasPrefix("Key") {
            return String(code.dropFirst(3))
        }
        if code.hasPrefix("Digit") {
            return String(code.dropFirst(5))
        }
        switch code {
        case "Enter": return "Return"
        case "MetaLeft", "MetaRight": return "Cmd"
        case "ShiftLeft", "ShiftRight": return "Shift"
        case "AltLeft", "AltRight": return "Option"
        case "ControlLeft", "ControlRight": return "Ctrl"
        default: return code
        }
    }

    private static let w3cCodeTable: [UInt16: String] = [
        // Alpha
        0: "KeyA",
        1: "KeyS",
        2: "KeyD",
        3: "KeyF",
        4: "KeyH",
        5: "KeyG",
        6: "KeyZ",
        7: "KeyX",
        8: "KeyC",
        9: "KeyV",
        11: "KeyB",
        12: "KeyQ",
        13: "KeyW",
        14: "KeyE",
        15: "KeyR",
        16: "KeyY",
        17: "KeyT",
        31: "KeyO",
        32: "KeyU",
        34: "KeyI",
        35: "KeyP",
        37: "KeyL",
        38: "KeyJ",
        40: "KeyK",
        45: "KeyN",
        46: "KeyM",

        // Digits & Top Row Punctuation
        18: "Digit1",
        19: "Digit2",
        20: "Digit3",
        21: "Digit4",
        22: "Digit6",
        23: "Digit5",
        24: "Equal",
        25: "Digit9",
        26: "Digit7",
        27: "Minus",
        28: "Digit8",
        29: "Digit0",
        50: "Backquote",

        // Punctuation
        30: "BracketRight",
        33: "BracketLeft",
        39: "Quote",
        41: "Semicolon",
        42: "Backslash",
        43: "Comma",
        44: "Slash",
        47: "Period",

        // Core Controls & Modifiers
        36: "Enter",
        48: "Tab",
        49: "Space",
        51: "Backspace",
        53: "Escape",
        54: "MetaRight",
        55: "MetaLeft",
        56: "ShiftLeft",
        57: "CapsLock",
        58: "AltLeft",
        59: "ControlLeft",
        60: "ShiftRight",
        61: "AltRight",
        62: "ControlRight",

        // Function Keys
        122: "F1",
        120: "F2",
        99: "F3",
        118: "F4",
        96: "F5",
        97: "F6",
        98: "F7",
        100: "F8",
        101: "F9",
        109: "F10",
        103: "F11",
        111: "F12",

        // Navigation & Arrows
        114: "Insert",
        115: "Home",
        116: "PageUp",
        117: "Delete",
        119: "End",
        121: "PageDown",
        123: "ArrowLeft",
        124: "ArrowRight",
        125: "ArrowDown",
        126: "ArrowUp",

        // Numpad
        65: "NumpadDecimal",
        67: "NumpadMultiply",
        69: "NumpadAdd",
        71: "NumLock",
        75: "NumpadDivide",
        76: "NumpadEnter",
        78: "NumpadSubtract",
        82: "Numpad0",
        83: "Numpad1",
        84: "Numpad2",
        85: "Numpad3",
        86: "Numpad4",
        87: "Numpad5",
        88: "Numpad6",
        89: "Numpad7",
        91: "Numpad8",
        92: "Numpad9"
    ]

    // Approximate normalized column positions across a standard macOS keyboard mapped to [-0.38, +0.38].
    private static let keyPanTable: [UInt16: Float] = [
        // Row 1 (Function / Esc)
        53: -0.38, // Esc
        122: -0.32, // F1
        120: -0.26, // F2
        99: -0.20, // F3
        118: -0.14, // F4
        96: -0.07, // F5
        97: 0.00, // F6
        98: 0.06, // F7
        100: 0.13, // F8
        101: 0.19, // F9
        109: 0.25, // F10
        103: 0.31, // F11
        111: 0.38, // F12

        // Row 2 (Numbers)
        50: -0.38, // `~
        18: -0.33, // 1
        19: -0.27, // 2
        20: -0.21, // 3
        21: -0.15, // 4
        23: -0.09, // 5
        22: -0.03, // 6
        26: 0.03, // 7
        28: 0.09, // 8
        25: 0.15, // 9
        29: 0.21, // 0
        27: 0.27, // -
        24: 0.32, // =
        51: 0.38, // Delete / Backspace

        // Row 3 (QWERTY)
        48: -0.37, // Tab
        12: -0.30, // Q
        13: -0.24, // W
        14: -0.18, // E
        15: -0.11, // R
        17: -0.05, // T
        16: 0.02, // Y
        32: 0.08, // U
        34: 0.14, // I
        31: 0.21, // O
        35: 0.27, // P
        33: 0.32, // [
        30: 0.36, // ]
        42: 0.38, // \

        // Row 4 (ASDF)
        57: -0.37, // Caps Lock
        0: -0.29, // A
        1: -0.22, // S
        2: -0.16, // D
        3: -0.09, // F
        5: -0.03, // G
        4: 0.04, // H
        38: 0.10, // J
        40: 0.17, // K
        37: 0.23, // L
        41: 0.29, // ;
        39: 0.34, // '
        36: 0.38, // Return

        // Row 5 (ZXCV)
        56: -0.36, // Left Shift
        6: -0.26, // Z
        7: -0.19, // X
        8: -0.13, // C
        9: -0.06, // V
        11: 0.01, // B
        45: 0.07, // N
        46: 0.14, // M
        43: 0.20, // ,
        47: 0.26, // .
        44: 0.31, // /
        60: 0.37, // Right Shift

        // Row 6 (Bottom modifiers, Space, Arrows)
        63: -0.38, // Fn
        59: -0.33, // Left Control
        58: -0.26, // Left Option
        55: -0.18, // Left Command
        49: 0.00, // Space
        54: 0.17, // Right Command
        61: 0.25, // Right Option
        62: 0.31, // Right Control
        123: 0.30, // Left Arrow
        125: 0.34, // Down Arrow
        126: 0.34, // Up Arrow
        124: 0.38, // Right Arrow

        // Navigation / Numpad
        117: 0.36, // Forward Delete
        76: 0.38 // Keypad Enter
    ]
}
