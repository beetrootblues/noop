import SwiftUI

/// Where a readable content column sits inside its container.
public enum DuoColumnAlignment: Equatable, Sendable {
    case leading
    case center
    case trailing

    public var swiftUIAlignment: Alignment {
        switch self {
        case .leading: return .leading
        case .center: return .center
        case .trailing: return .trailing
        }
    }
}

/// The column geometry a scrolling screen should use for the space it actually has.
///
/// iPhone Duo makes the old phone assumptions unsafe in three distinct ways: the
/// inner display is regular-width, the tab bar can move to a vertical edge, and a
/// partially folded hinge can divide the container. This value is resolved from
/// container geometry, size class and (on iOS 27.1) reserved regions — never from
/// a device model, interface idiom or orientation.
public struct DuoColumnLayout: Equatable, Sendable {
    public let maxWidth: CGFloat
    public let alignment: DuoColumnAlignment
    public let bottomClearance: CGFloat

    public init(maxWidth: CGFloat, alignment: DuoColumnAlignment, bottomClearance: CGFloat) {
        self.maxWidth = maxWidth
        self.alignment = alignment
        self.bottomClearance = bottomClearance
    }
}

public enum DuoAdaptiveLayout {
    /// Resolve the readable column for one container.
    ///
    /// - A vertical division (book pose) keeps the column wholly on the larger
    ///   side of the fold instead of letting cards cross the hinge.
    /// - A horizontal division (tabletop pose) does not narrow the column: the
    ///   content scrolls vertically across that axis by design.
    /// - A tall occlusion region anchored to a side edge is the vertical
    ///   system-bar cluster, so the floating bottom tab bar clearance is no
    ///   longer owed. Small camera/Dynamic Island occlusions do not qualify.
    public static func resolve(
        containerSize: CGSize,
        isRegularWidth: Bool,
        divisionFrame: CGRect?,
        occlusionFrames: [CGRect],
        readableMaxWidth: CGFloat = 700,
        bottomBarClearance: CGFloat = NoopMetrics.tabBarClearance,
        sideBarClearance: CGFloat = 24
    ) -> DuoColumnLayout {
        let hasVerticalBar = occlusionFrames.contains { frame in
            frame.width >= 40
                && frame.height > frame.width * 2
                && (frame.minX <= 1 || frame.maxX >= containerSize.width - 1)
        }
        let bottomClearance = hasVerticalBar ? sideBarClearance : bottomBarClearance

        if let divisionFrame, divisionFrame.height > divisionFrame.width {
            let leadingWidth = max(0, divisionFrame.minX)
            let trailingWidth = max(0, containerSize.width - divisionFrame.maxX)
            if leadingWidth >= trailingWidth {
                return DuoColumnLayout(
                    maxWidth: min(readableMaxWidth, leadingWidth),
                    alignment: .leading,
                    bottomClearance: bottomClearance)
            }
            return DuoColumnLayout(
                maxWidth: min(readableMaxWidth, trailingWidth),
                alignment: .trailing,
                bottomClearance: bottomClearance)
        }

        if isRegularWidth {
            return DuoColumnLayout(
                maxWidth: min(readableMaxWidth, containerSize.width),
                alignment: .center,
                bottomClearance: bottomClearance)
        }

        return DuoColumnLayout(
            maxWidth: .infinity,
            alignment: .leading,
            bottomClearance: bottomClearance)
    }
}

#if os(iOS)
public extension GeometryProxy {
    /// Resolve `DuoColumnLayout` from this proxy, reading iOS 27.1 reserved
    /// regions when the SDK and OS both provide them.
    ///
    /// The compiler gate matters as much as the availability gate: this package
    /// still builds in CI with older Xcode/SDK pairs, where
    /// `reservedRegions(kind:)` does not exist at all. Xcode 27 ships Swift 6.4,
    /// so older compilers take the size-class-only path and newer ones get the
    /// hinge/vertical-bar geometry, availability-checked for iOS 17–27.0.
    func duoColumnLayout(isRegularWidth: Bool) -> DuoColumnLayout {
        #if compiler(>=6.4)
        if #available(iOS 27.1, *) {
            return DuoAdaptiveLayout.resolve(
                containerSize: size,
                isRegularWidth: isRegularWidth,
                divisionFrame: reservedRegions(kind: .division).first?.frame,
                occlusionFrames: reservedRegions(kind: .occlusion).map(\.frame))
        }
        #endif
        return DuoAdaptiveLayout.resolve(
            containerSize: size,
            isRegularWidth: isRegularWidth,
            divisionFrame: nil,
            occlusionFrames: [])
    }
}
#endif
