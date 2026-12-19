import SwiftUI

/// Shared signature accent and visual tokens for the `ygercan/Mac*` utility family.
enum MacSignatureStyle {
    static let accent = Color.cyan
}

extension View {
    @ViewBuilder
    func adaptiveCardSurface(
        tint: Color = .secondary,
        fillOpacity: Double = 0.10,
        strokeOpacity: Double = 0.16
    ) -> some View {
        if #available(macOS 26.0, *) {
            self
                .background(
                    ConcentricRectangle(corners: .concentric(minimum: .fixed(10)), isUniform: true)
                        .fill(tint.opacity(fillOpacity))
                )
                .overlay(
                    ConcentricRectangle(corners: .concentric(minimum: .fixed(10)), isUniform: true)
                        .stroke(tint.opacity(strokeOpacity), lineWidth: 0.5)
                )
        } else {
            self
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(tint.opacity(fillOpacity))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(tint.opacity(strokeOpacity), lineWidth: 0.5)
                )
        }
    }

    @ViewBuilder
    func adaptivePrimaryButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glassProminent)
        } else {
            self.buttonStyle(.borderedProminent)
        }
    }

    @ViewBuilder
    func adaptiveSecondaryButtonStyle() -> some View {
        if #available(macOS 26.0, *) {
            self.buttonStyle(.glass)
        } else {
            self.buttonStyle(.bordered)
        }
    }
}
