import CoreGraphics
import Foundation
import Testing
@testable import RemoteBuddy
@testable import RemoteHIDHelperSupport

struct RemoteHIDHelperSupportTests {
    @Test func isAllowedDeviceEnforcesAllowlistAndBlocksBuiltins() {
        #expect(
            RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x620A,
                productID: 0x0407,
                transport: "Bluetooth Low Energy"
            )
        )
        #expect(
            RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x2717,
                productID: 0x32B8,
                transport: "Bluetooth Low Energy"
            )
        )
        #expect(
            RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x18D1,
                productID: 0x9450,
                transport: "Bluetooth Low Energy"
            )
        )
        #expect(
            RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x18D1,
                productID: 0x9451,
                transport: "Bluetooth Low Energy"
            )
        )
        #expect(
            !RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x05AC,
                productID: 0x024F,
                transport: "Bluetooth"
            )
        )
        #expect(
            !RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x004C,
                productID: 0x0269,
                transport: "Bluetooth Low Energy"
            )
        )
        for blockedTransport in ["SPI", "spi", "FIFO", "AID"] {
            #expect(
                !RemoteHIDHelper.isAllowedDevice(
                    vendorID: 0x620A,
                    productID: 0x0407,
                    transport: blockedTransport
                )
            )
        }
        #expect(
            !RemoteHIDHelper.isAllowedDevice(
                vendorID: 0x1234,
                productID: 0x5678,
                transport: "USB"
            )
        )
    }

    @Test func codeSigningRequirementValidatesIdentityAndLeafHash() {
        let upperHash = "ABCDEF0123456789ABCDEF0123456789ABCDEF01"
        #expect(
            RemoteHIDHelper.codeSigningRequirement(
                bundleIdentifier: "com.zfdang.remote-buddy",
                leafCertificateSHA1Hex: upperHash
            ) == "identifier \"com.zfdang.remote-buddy\" and certificate leaf = H\"abcdef0123456789abcdef0123456789abcdef01\""
        )
        #expect(
            RemoteHIDHelper.codeSigningRequirement(
                bundleIdentifier: "com.zfdang.remote-buddy",
                leafCertificateSHA1Hex: "too-short"
            ) == nil
        )
        #expect(
            RemoteHIDHelper.codeSigningRequirement(
                bundleIdentifier: "com.zfdang.remote-buddy",
                leafCertificateSHA1Hex: String(repeating: "g", count: 40)
            ) == nil
        )
        #expect(
            RemoteHIDHelper.codeSigningRequirement(
                bundleIdentifier: "",
                leafCertificateSHA1Hex: upperHash
            ) == nil
        )
        #expect(
            RemoteHIDHelper.codeSigningRequirement(
                bundleIdentifier: "bad\"id",
                leafCertificateSHA1Hex: upperHash
            ) == nil
        )
    }

    @Test func g10sMouseReportDecodesSignedDeltasAndButtons() {
        let withID = Data([0x04, 0x01, 0x03, 0xFE, 0xFF])
        let decodedWithID = G10SProBTProtocol.decodeMouseReport(reportID: 4, data: withID)
        #expect(
            decodedWithID == G10SProBTProtocol.MouseReport(
                buttons: 0x01,
                deltaX: 3,
                deltaY: -2,
                wheel: -1
            )
        )
        #expect(decodedWithID?.leftButtonPressed == true)

        let payloadOnly = Data([0x00, 0xFB, 0x05, 0x02])
        let decodedPayload = G10SProBTProtocol.decodeMouseReport(reportID: 4, data: payloadOnly)
        #expect(
            decodedPayload == G10SProBTProtocol.MouseReport(
                buttons: 0x00,
                deltaX: -5,
                deltaY: 5,
                wheel: 2
            )
        )
        #expect(decodedPayload?.leftButtonPressed == false)

        #expect(G10SProBTProtocol.decodeMouseReport(reportID: 1, data: withID) == nil)
        #expect(G10SProBTProtocol.decodeMouseReport(reportID: 4, data: Data([0x04, 0x00])) == nil)
    }

    @Test func airMouseStateClampsAndPreventsStuckLeftButton() {
        let displays = [CGRect(x: 0, y: 0, width: 100, height: 100)]
        var state = AirMouseState()

        let moved = state.actions(
            for: .init(buttons: 0, deltaX: 10, deltaY: -20, wheel: 0),
            currentLocation: CGPoint(x: 5, y: 5),
            displays: displays
        )
        #expect(moved == [.move(CGPoint(x: 15, y: 0))])

        let down = state.actions(
            for: .init(buttons: 1, deltaX: 0, deltaY: 0, wheel: 0),
            currentLocation: CGPoint(x: 15, y: 0),
            displays: displays
        )
        #expect(down == [.leftDown(CGPoint(x: 15, y: 0))])
        #expect(state.leftButtonPressed)

        let drag = state.actions(
            for: .init(buttons: 1, deltaX: 10, deltaY: 12, wheel: 0),
            currentLocation: CGPoint(x: 15, y: 0),
            displays: displays
        )
        #expect(drag == [.leftDrag(CGPoint(x: 25, y: 12))])

        let releasedOnError = state.releaseActions(currentLocation: CGPoint(x: 25, y: 12))
        #expect(releasedOnError == [.leftUp(CGPoint(x: 25, y: 12))])
        #expect(!state.leftButtonPressed)
        #expect(state.releaseActions(currentLocation: CGPoint(x: 25, y: 12)).isEmpty)
    }

    @Test func seizurePolicyRequiresOutputReadyForG10S() {
        #expect(HIDRemoteMonitor.shouldAttemptSeizure(for: .g10sProBT, outputReady: true))
        #expect(!HIDRemoteMonitor.shouldAttemptSeizure(for: .g10sProBT, outputReady: false))
        #expect(!HIDRemoteMonitor.shouldAttemptSeizure(for: .t1Remote, outputReady: true))
        #expect(HIDRemoteMonitor.shouldAttemptSeizure(for: .xiaomi, outputReady: false))
        #expect(HIDRemoteMonitor.shouldAttemptSeizure(for: .googleATVV, outputReady: false))
    }
}
