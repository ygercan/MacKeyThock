import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import IOKit.hid
import os

/// Listens globally to keyboard down/up and modifier events via listen-only `CGEventTap`,
/// falling back to `NSEvent` global monitoring if `CGEventTap` is unavailable.
final class KeyEventListener: @unchecked Sendable {
    typealias KeyCallback = @Sendable (UInt16, Bool) -> Void

    private static let logger = Logger(subsystem: "com.ygercan.mackeythock", category: "KeyEventListener")

    private let lock = NSLock()
    private var tapThread: Thread?
    private var runLoop: CFRunLoop?
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var globalMonitorToken: Any?
    private var callback: KeyCallback?
    private var lastFlags: CGEventFlags = []
    private var pressedModifiers: Set<UInt16> = []
    private var isRunning: Bool = false

    init() {}

    deinit {
        stop()
    }

    static func hasInputMonitoringPermission() -> Bool {
        CGPreflightListenEventAccess() || (IOHIDCheckAccess(kIOHIDRequestTypeListenEvent) == kIOHIDAccessTypeGranted)
    }

    @discardableResult
    static func requestInputMonitoringPermission() -> Bool {
        let cgGranted = CGRequestListenEventAccess()
        let hidGranted = IOHIDRequestAccess(kIOHIDRequestTypeListenEvent)
        return cgGranted || hidGranted
    }

    @MainActor
    static func openInputMonitoringSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent") {
            NSWorkspace.shared.open(url)
        }
    }

    @discardableResult
    func start(onKeyEvent: @escaping KeyCallback) -> Bool {
        stop()

        let readySemaphore = DispatchSemaphore(value: 0)

        lock.withLock {
            self.callback = onKeyEvent
            self.lastFlags = []
            self.pressedModifiers = []
        }

        let thread = Thread { [weak self] in
            guard let self else {
                readySemaphore.signal()
                return
            }

            let mask: CGEventMask =
                (1 << CGEventType.keyDown.rawValue) |
                (1 << CGEventType.keyUp.rawValue) |
                (1 << CGEventType.flagsChanged.rawValue)

            let userInfo = Unmanaged.passUnretained(self).toOpaque()
            guard let tap = CGEvent.tapCreate(
                tap: .cgSessionEventTap,
                place: .headInsertEventTap,
                options: .listenOnly,
                eventsOfInterest: mask,
                callback: KeyEventListener.tapCallback,
                userInfo: userInfo
            ) else {
                Self.logger.warning("CGEvent.tapCreate returned nil; will try NSEvent global monitor fallback.")
                readySemaphore.signal()
                return
            }

            let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
            let currentLoop = CFRunLoopGetCurrent()

            self.lock.withLock {
                self.eventTap = tap
                self.runLoopSource = source
                self.runLoop = currentLoop
                self.isRunning = true
            }

            if let source {
                CFRunLoopAddSource(currentLoop, source, .commonModes)
            }
            CGEvent.tapEnable(tap: tap, enable: true)
            readySemaphore.signal()

            CFRunLoopRun()
        }

        thread.name = "com.ygercan.mackeythock.eventtap"
        thread.qualityOfService = .userInteractive
        lock.withLock {
            self.tapThread = thread
        }
        thread.start()

        readySemaphore.wait()
        let tapStarted = lock.withLock { self.isRunning }
        if tapStarted {
            return true
        }

        // Fall back to NSEvent global monitor only when listen-event or accessibility trust is present.
        let fallbackAllowed = Self.hasInputMonitoringPermission() || AXIsProcessTrusted()
        if fallbackAllowed, installNSEventGlobalMonitor() {
            return true
        }

        stop()
        return false
    }

    func stop() {
        let (tap, source, loop, monitor) = lock.withLock { () -> (CFMachPort?, CFRunLoopSource?, CFRunLoop?, Any?) in
            let state = (eventTap, runLoopSource, runLoop, globalMonitorToken)
            eventTap = nil
            runLoopSource = nil
            runLoop = nil
            tapThread = nil
            globalMonitorToken = nil
            callback = nil
            isRunning = false
            return state
        }

        if let tap {
            CGEvent.tapEnable(tap: tap, enable: false)
            CFMachPortInvalidate(tap)
        }
        if let loop, let source {
            CFRunLoopRemoveSource(loop, source, .commonModes)
        }
        if let loop {
            CFRunLoopStop(loop)
        }
        if let monitor {
            nonisolated(unsafe) let token = monitor
            if Thread.isMainThread {
                NSEvent.removeMonitor(token)
            } else {
                DispatchQueue.main.async {
                    NSEvent.removeMonitor(token)
                }
            }
        }
    }

    private func installNSEventGlobalMonitor() -> Bool {
        let installBlock: @Sendable () -> Any? = { [weak self] in
            NSEvent.addGlobalMonitorForEvents(matching: [.keyDown, .keyUp, .flagsChanged]) { [weak self] event in
                self?.handleNSEvent(event)
            }
        }

        let token: Any?
        if Thread.isMainThread {
            token = installBlock()
        } else {
            token = DispatchQueue.main.sync(execute: installBlock)
        }

        guard let token else {
            Self.logger.error("NSEvent.addGlobalMonitorForEvents returned nil.")
            return false
        }

        lock.withLock {
            self.globalMonitorToken = token
            self.isRunning = true
        }
        Self.logger.info("Using NSEvent global monitor fallback.")
        return true
    }

    private func handleNSEvent(_ event: NSEvent) {
        let keyCode = event.keyCode
        switch event.type {
        case .keyDown:
            if event.isARepeat { return }
            let cb = lock.withLock { callback }
            cb?(keyCode, true)

        case .keyUp:
            let cb = lock.withLock { callback }
            cb?(keyCode, false)

        case .flagsChanged:
            let cgFlags = event.cgEvent?.flags ?? Self.cgFlags(from: event.modifierFlags)
            processFlagsChanged(keyCode: keyCode, flags: cgFlags)

        default:
            break
        }
    }

    private static let tapCallback: CGEventTapCallBack = { _, type, event, userInfo in
        guard let userInfo else {
            return Unmanaged.passUnretained(event)
        }
        let listener = Unmanaged<KeyEventListener>.fromOpaque(userInfo).takeUnretainedValue()
        listener.handleEvent(type: type, event: event)
        return Unmanaged.passUnretained(event)
    }

    private func handleEvent(type: CGEventType, event: CGEvent) {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            let tap = lock.withLock { eventTap }
            if let tap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return
        }

        let keyCode = UInt16(event.getIntegerValueField(.keyboardEventKeycode))

        switch type {
        case .keyDown:
            if event.getIntegerValueField(.keyboardEventAutorepeat) == 1 {
                return
            }
            let cb = lock.withLock { callback }
            cb?(keyCode, true)

        case .keyUp:
            let cb = lock.withLock { callback }
            cb?(keyCode, false)

        case .flagsChanged:
            processFlagsChanged(keyCode: keyCode, flags: event.flags)

        default:
            break
        }
    }

    private func processFlagsChanged(keyCode: UInt16, flags: CGEventFlags) {
        let (cb, isDown): (KeyCallback?, Bool?) = lock.withLock {
            guard let mask = Self.modifierMask(for: keyCode) else {
                lastFlags = flags
                return (nil, nil)
            }
            let wasSet = lastFlags.contains(mask)
            let isSet = flags.contains(mask)
            let resolvedDown: Bool
            if wasSet != isSet {
                resolvedDown = isSet
            } else {
                resolvedDown = !pressedModifiers.contains(keyCode)
            }
            if resolvedDown {
                pressedModifiers.insert(keyCode)
            } else {
                pressedModifiers.remove(keyCode)
            }
            lastFlags = flags
            return (callback, resolvedDown)
        }
        if let cb, let isDown {
            cb(keyCode, isDown)
        }
    }

    private static func cgFlags(from nsFlags: NSEvent.ModifierFlags) -> CGEventFlags {
        var result: CGEventFlags = []
        if nsFlags.contains(.shift) { result.insert(.maskShift) }
        if nsFlags.contains(.control) { result.insert(.maskControl) }
        if nsFlags.contains(.option) { result.insert(.maskAlternate) }
        if nsFlags.contains(.command) { result.insert(.maskCommand) }
        if nsFlags.contains(.capsLock) { result.insert(.maskAlphaShift) }
        if nsFlags.contains(.function) { result.insert(.maskSecondaryFn) }
        return result
    }

    private static func modifierMask(for keyCode: UInt16) -> CGEventFlags? {
        switch keyCode {
        case 56, 60:
            return .maskShift
        case 59, 62:
            return .maskControl
        case 58, 61:
            return .maskAlternate
        case 55, 54:
            return .maskCommand
        case 57:
            return .maskAlphaShift
        case 63:
            return .maskSecondaryFn
        default:
            return nil
        }
    }
}
