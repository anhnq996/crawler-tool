import XCTest
@testable import TVRemote

final class TVProtocolPayloadTests: XCTestCase {
    func testSamsungWebSocketURLWithTokenAndBase64Name() {
        let url = SamsungTizenClient.makeWebSocketURL(
            ipAddress: "192.168.1.42",
            port: 8002,
            useTLS: true,
            appName: "BeamRemote",
            token: "99887766"
        )
        XCTAssertEqual(url?.scheme, "wss")
        XCTAssertEqual(url?.host, "192.168.1.42")
        XCTAssertEqual(url?.port, 8002)
        let query = url?.query ?? ""
        XCTAssertTrue(query.contains("name=QmVhbVJlbW90ZQ=="))
        XCTAssertTrue(query.contains("token=99887766"))
    }

    func testSamsungKeyPayloadAndTokenExtraction() {
        let payload = SamsungTizenClient.commandPayloadString(for: .volumeUp)
        XCTAssertNotNil(payload)
        XCTAssertTrue(payload?.contains("KEY_VOLUP") == true)

        let textPayload = SamsungTizenClient.commandPayloadString(for: .sendText("Stranger Things"))
        XCTAssertNotNil(textPayload)
        XCTAssertTrue(textPayload?.contains("SendInputString") == true)

        let connectEvent = #"{"event":"ms.channel.connect","data":{"token":"42424242","id":"client-1"}}"#
        XCTAssertEqual(SamsungTizenClient.extractPairingToken(from: connectEvent), "42424242")
    }

    func testSamsungDeviceInfoJSONParser() throws {
        let json = """
        {
          "device": {
            "name": "[TV] Living Room QLED",
            "modelName": "QN65Q80C",
            "wifiMac": "aa:bb:cc:11:22:33",
            "TokenAuthSupport": "true"
          }
        }
        """
        let meta = SamsungTizenClient.parseDeviceInfo(Data(json.utf8))
        XCTAssertEqual(meta?.name, "[TV] Living Room QLED")
        XCTAssertEqual(meta?.modelName, "QN65Q80C")
        XCTAssertEqual(meta?.macAddress, "AA:BB:CC:11:22:33")
        XCTAssertEqual(meta?.supportsTokenAuth, true)
    }

    func testLGWebOSSSAPHandshakeAndCommands() {
        let reg = LGWebOSClient.registrationPayloadString(clientKey: "lg-key-123")
        XCTAssertTrue(reg?.contains("lg-key-123") == true)

        let registeredJSON = #"{"id":"register_0","type":"registered","payload":{"client-key":"fresh-lg-key"}}"#
        XCTAssertEqual(LGWebOSClient.parseRegistrationOutcome(from: registeredJSON), .registered("fresh-lg-key"))

        let promptJSON = #"{"id":"register_0","type":"response","payload":{"pairingType":"PROMPT"}}"#
        XCTAssertEqual(LGWebOSClient.parseRegistrationOutcome(from: promptJSON), .promptDisplayed)

        let volumeCmd = LGWebOSClient.commandPayloadString(for: .volumeUp, requestID: "req_1")
        XCTAssertTrue(volumeCmd?.contains("ssap://audio/volumeUp") == true)

        let launchNetflix = LGWebOSClient.commandPayloadString(for: .launchApp(.netflix), requestID: "req_2")
        XCTAssertTrue(launchNetflix?.contains("ssap://system.launcher/launch") == true)
        XCTAssertTrue(launchNetflix?.contains("netflix") == true)

        let pointerJSON = #"{"id":"ptr_init","type":"response","payload":{"socketPath":"ws://192.168.1.42:3000/resources/abc/netinput.pointer.sock"}}"#
        XCTAssertEqual(
            LGWebOSClient.extractPointerSocketPath(from: pointerJSON),
            "ws://192.168.1.42:3000/resources/abc/netinput.pointer.sock"
        )
        XCTAssertEqual(LGWebOSClient.pointerButtonPayload(for: .up), "type:button\nname:UP\n\n")
        XCTAssertNil(LGWebOSClient.pointerButtonPayload(for: .volumeUp))
    }

    func testRokuECPCommandURLsAndXMLInfoParser() {
        let volURLs = RokuECPClient.requestURLs(for: .volumeUp, ipAddress: "192.168.1.99")
        XCTAssertEqual(volURLs.first?.absoluteString, "http://192.168.1.99:8060/keypress/VolumeUp")

        let appURLs = RokuECPClient.requestURLs(for: .launchApp(.youtube), ipAddress: "192.168.1.99")
        XCTAssertEqual(appURLs.first?.absoluteString, "http://192.168.1.99:8060/launch/837")

        let textURLs = RokuECPClient.requestURLs(for: .sendText("Hi"), ipAddress: "192.168.1.99")
        XCTAssertEqual(textURLs.count, 2)
        XCTAssertEqual(textURLs[0].path, "/keypress/Lit_H")
        XCTAssertEqual(textURLs[1].path, "/keypress/Lit_i")

        let specialURLs = RokuECPClient.requestURLs(for: .sendText("A/B C"), ipAddress: "192.168.1.99")
        XCTAssertEqual(specialURLs.map(\.absoluteString), [
            "http://192.168.1.99:8060/keypress/Lit_A",
            "http://192.168.1.99:8060/keypress/Lit_%2F",
            "http://192.168.1.99:8060/keypress/Lit_B",
            "http://192.168.1.99:8060/keypress/Lit_%20",
            "http://192.168.1.99:8060/keypress/Lit_C"
        ])

        let xml = """
        <device-info>
          <friendly-device-name>Bedroom Roku TV</friendly-device-name>
          <model-name>TCL 55S455</model-name>
          <serial-number>X00112233</serial-number>
          <wifi-mac>11:22:33:44:55:66</wifi-mac>
        </device-info>
        """
        let meta = RokuECPClient.parseDeviceInfoXML(xml)
        XCTAssertEqual(meta?.friendlyName, "Bedroom Roku TV")
        XCTAssertEqual(meta?.modelName, "TCL 55S455")
        XCTAssertEqual(meta?.macAddress, "11:22:33:44:55:66")
    }
}
