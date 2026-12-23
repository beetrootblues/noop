import XCTest
@testable import StrandDesign

final class DuoAdaptiveLayoutTests: XCTestCase {
    func testCompactPhoneKeepsFullWidthAndBottomClearance() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 402, height: 874),
            isRegularWidth: false,
            divisionFrame: nil,
            occlusionFrames: [])

        XCTAssertEqual(layout.maxWidth, .infinity)
        XCTAssertEqual(layout.alignment, .leading)
        XCTAssertEqual(layout.bottomClearance, NoopMetrics.tabBarClearance)
    }

    func testRegularInnerDisplayCapsAndCentresColumn() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 951, height: 669),
            isRegularWidth: true,
            divisionFrame: nil,
            occlusionFrames: [])

        XCTAssertEqual(layout.maxWidth, 700)
        XCTAssertEqual(layout.alignment, .center)
    }

    func testVerticalSystemBarRemovesBottomTabClearance() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 466, height: 678),
            isRegularWidth: false,
            divisionFrame: nil,
            occlusionFrames: [CGRect(x: 382, y: 0, width: 84, height: 678)])

        XCTAssertEqual(layout.bottomClearance, 24)
    }

    func testCameraOcclusionDoesNotCountAsVerticalBar() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 466, height: 678),
            isRegularWidth: false,
            divisionFrame: nil,
            occlusionFrames: [CGRect(x: 410, y: 24, width: 56, height: 56)])

        XCTAssertEqual(layout.bottomClearance, NoopMetrics.tabBarClearance)
    }

    func testBookPoseKeepsColumnOnLargerSideOfFold() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 951, height: 669),
            isRegularWidth: true,
            divisionFrame: CGRect(x: 450, y: 0, width: 25, height: 669),
            occlusionFrames: [])

        XCTAssertEqual(layout.maxWidth, 476)
        XCTAssertEqual(layout.alignment, .trailing)
    }

    func testTabletopDivisionDoesNotNarrowScrollingColumn() {
        let layout = DuoAdaptiveLayout.resolve(
            containerSize: CGSize(width: 669, height: 951),
            isRegularWidth: true,
            divisionFrame: CGRect(x: 0, y: 463, width: 669, height: 25),
            occlusionFrames: [])

        XCTAssertEqual(layout.maxWidth, 669)
        XCTAssertEqual(layout.alignment, .center)
    }
}
