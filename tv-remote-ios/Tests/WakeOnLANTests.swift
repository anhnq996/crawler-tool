import XCTest
@testable import TVRemote

final class WakeOnLANTests: XCTestCase {
    func testParseAndFormatMACAddresses() {
        XCTAssertEqual(WakeOnLANService.formatMACAddress("aa-bb-cc-dd-ee-ff"), "AA:BB:CC:DD:EE:FF")
        XCTAssertEqual(WakeOnLANService.formatMACAddress("aabbccddeeff"), "AA:BB:CC:DD:EE:FF")
        XCTAssertNil(WakeOnLANService.formatMACAddress("invalid-mac"))
        XCTAssertNil(WakeOnLANService.formatMACAddress("AA:BB:CC:DD:EE"))
        XCTAssertNil(WakeOnLANService.formatMACAddress("GG:BB:CC:DD:EE:FF"))
    }

    func testBuildMagicPacketProduces102Bytes() throws {
        let packet = try WakeOnLANService.buildMagicPacket(macAddress: "10:20:30:40:50:60")
        XCTAssertEqual(packet.count, 102)
        XCTAssertEqual(Array(packet.prefix(6)), [0xFF, 0xFF, 0xFF, 0xFF, 0xFF, 0xFF])
        let firstMacSlice = Array(packet[6..<12])
        XCTAssertEqual(firstMacSlice, [0x10, 0x20, 0x30, 0x40, 0x50, 0x60])
        let lastMacSlice = Array(packet[96..<102])
        XCTAssertEqual(lastMacSlice, [0x10, 0x20, 0x30, 0x40, 0x50, 0x60])
    }

    func testSubnetBroadcastCalculation() {
        XCTAssertEqual(WakeOnLANService.subnetBroadcastAddress(for: "192.168.50.14"), "192.168.50.255")
        XCTAssertEqual(WakeOnLANService.subnetBroadcastAddress(for: "livingroom.local"), AppConstants.wolBroadcastHost)
    }

    func testPrivateLANHostValidatorRejectsPublicDomains() {
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("192.168.1.42"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("10.0.0.15"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("172.16.5.2"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("169.254.1.1"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("127.0.0.1"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("localhost"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("LOCALHOST"))
        XCTAssertTrue(LANHostValidator.isPrivateLANHost("samsung-tv.local"))
        XCTAssertTrue(LANHostValidator.isValidLANTargetHost("demo-tv.local"))
        XCTAssertFalse(LANHostValidator.isPrivateLANHost("172.32.0.1"))
        XCTAssertFalse(LANHostValidator.isPrivateLANHost("8.8.8.8"))
        XCTAssertFalse(LANHostValidator.isValidLANTargetHost("8.8.8.8"))
        XCTAssertFalse(LANHostValidator.isPrivateLANHost("evil.com"))
        XCTAssertFalse(LANHostValidator.isValidLANTargetHost("999.999.1.1"))
    }
}
