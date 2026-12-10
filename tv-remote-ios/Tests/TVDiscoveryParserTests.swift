import XCTest
@testable import TVRemote

final class TVDiscoveryParserTests: XCTestCase {
    func testParseRokuSSDPResponseUsesLocationHost() {
        let ssdp = """
        HTTP/1.1 200 OK\r
        CACHE-CONTROL: max-age=3600\r
        ST: roku:ecp\r
        LOCATION: http://192.168.1.77:8060/\r
        USN: uuid:roku:ecp:YN00112233\r
        \r
        """
        let discovered = TVDiscoveryService.parseSSDPResponse(ssdp, sourceIP: "192.168.1.77")
        XCTAssertEqual(discovered?.brand, .roku)
        XCTAssertEqual(discovered?.ipAddress, "192.168.1.77")
        XCTAssertEqual(discovered?.port, 8060)
    }

    func testParseSamsungSSDPResponse() {
        let ssdp = """
        HTTP/1.1 200 OK
        ST: urn:samsung.com:device:RemoteControlReceiver:1
        LOCATION: http://192.168.1.88:7676/smp_11_
        SERVER: SHP, UPnP/1.0, Samsung UPnP SDK/1.0
        """
        let discovered = TVDiscoveryService.parseSSDPResponse(ssdp, sourceIP: "192.168.1.88")
        XCTAssertEqual(discovered?.brand, .samsungTizen)
        XCTAssertEqual(discovered?.ipAddress, "192.168.1.88")
        XCTAssertEqual(discovered?.port, 8002)
    }

    func testParseLGWebOSSSDPResponse() {
        let ssdp = """
        HTTP/1.1 200 OK
        ST: urn:lge-com:service:webos-second-screen:1
        LOCATION: http://192.168.1.99:1888/
        """
        let discovered = TVDiscoveryService.parseSSDPResponse(ssdp, sourceIP: "192.168.1.99")
        XCTAssertEqual(discovered?.brand, .lgWebOS)
        XCTAssertEqual(discovered?.ipAddress, "192.168.1.99")
        XCTAssertEqual(discovered?.port, 3000)
    }

    func testRejectSSDPFromPublicIP() {
        let ssdp = """
        HTTP/1.1 200 OK
        ST: roku:ecp
        LOCATION: http://8.8.8.8:8060/
        """
        XCTAssertNil(TVDiscoveryService.parseSSDPResponse(ssdp, sourceIP: "8.8.8.8"))
    }
}
