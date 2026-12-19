import XCTest
@testable import MacKeyThockCore

final class KeyboardLayoutMapperTests: XCTestCase {
    func testSoundClassMapping() {
        XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: 49), .space)
        XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: 36), .returnKey)
        XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: 76), .returnKey)
        XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: 51), .backspace)
        XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: 117), .backspace)

        for modCode: UInt16 in [54, 55, 56, 57, 58, 59, 60, 61, 62, 63] {
            XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: modCode), .modifier)
        }

        for alphaCode: UInt16 in [0, 1, 2, 38, 40, 37] {
            XCTAssertEqual(KeyboardLayoutMapper.soundClass(for: alphaCode), .alpha)
        }
    }

    func testW3CCodeMapping() {
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 49), "Space")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 36), "Enter")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 51), "Backspace")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 0), "KeyA")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 56), "ShiftLeft")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 55), "MetaLeft")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 53), "Escape")
        XCTAssertEqual(KeyboardLayoutMapper.w3cCode(for: 999), "KeyA")
    }

    func testStereoPanPolarityAndBounds() {
        let leftKeys: [UInt16] = [53, 48, 12, 0, 6, 56]
        let rightKeys: [UInt16] = [35, 36, 51, 60, 124]

        for key in leftKeys {
            let pan = KeyboardLayoutMapper.stereoPan(for: key)
            XCTAssertLessThan(pan, 0.0)
            XCTAssertGreaterThanOrEqual(pan, -0.4)
            XCTAssertLessThanOrEqual(pan, 0.4)
        }

        for key in rightKeys {
            let pan = KeyboardLayoutMapper.stereoPan(for: key)
            XCTAssertGreaterThan(pan, 0.0)
            XCTAssertGreaterThanOrEqual(pan, -0.4)
            XCTAssertLessThanOrEqual(pan, 0.4)
        }

        XCTAssertEqual(KeyboardLayoutMapper.stereoPan(for: 49), 0.0)
        XCTAssertEqual(KeyboardLayoutMapper.stereoPan(for: 999), 0.0)
    }

    func testDisplayKeyName() {
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 0), "A")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 18), "1")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 36), "Return")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 55), "Cmd")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 56), "Shift")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 58), "Option")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 59), "Ctrl")
        XCTAssertEqual(KeyboardLayoutMapper.displayKeyName(for: 49), "Space")
    }
}
