import Darwin
import Foundation
import Network
import Observation

@MainActor
@Observable
public final class TVDiscoveryService {
    public static let shared = TVDiscoveryService()

    public var discoveredTVs: [DiscoveredTV] = []
    public var isScanning: Bool = false
    public var lastScanError: String? = nil

    private var browsers: [NWBrowser] = []
    private var scanTask: Task<Void, Never>?
    private var resolveTasks: [Task<Void, Never>] = []
    private var resolvedEndpoints = Set<NWEndpoint>()

    public init() {}

    public func startScan(durationSeconds: Double = 5.0) {
        stopScan()

        discoveredTVs = []
        lastScanError = nil
        isScanning = true

        startBonjourBrowsers()

        scanTask = Task { [weak self] in
            let ssdpFound = await Self.performSSDPSearch(timeoutSeconds: min(3.5, durationSeconds))
            guard let self, !Task.isCancelled else { return }

            for tv in ssdpFound {
                let enriched = await self.enrichCandidate(tv)
                if !Task.isCancelled {
                    self.upsert(enriched)
                }
            }

            let remaining = max(0.5, durationSeconds - 3.5)
            try? await Task.sleep(for: .seconds(remaining))
            if !Task.isCancelled {
                self.stopScan()
            }
        }
    }

    public func stopScan() {
        scanTask?.cancel()
        scanTask = nil
        for task in resolveTasks {
            task.cancel()
        }
        resolveTasks = []
        for browser in browsers {
            browser.cancel()
        }
        browsers = []
        resolvedEndpoints.removeAll()
        isScanning = false
    }

    /// Probes a user-entered LAN IP address across Samsung (:8001), Roku (:8060), and LG (:3000).
    public func probeHost(_ ipAddress: String) async -> DiscoveredTV? {
        let cleanIP = ipAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard LANHostValidator.isValidLANTargetHost(cleanIP) else { return nil }

        if let samsung = await probeSamsung(ipAddress: cleanIP) {
            upsert(samsung)
            return samsung
        }
        if let roku = await probeRoku(ipAddress: cleanIP) {
            upsert(roku)
            return roku
        }
        if await probeTCPPort(ipAddress: cleanIP, port: 3000) {
            let lg = DiscoveredTV(
                name: "LG webOS TV",
                ipAddress: cleanIP,
                port: 3000,
                brand: .lgWebOS,
                discoverySource: "Direct Probe"
            )
            upsert(lg)
            return lg
        }
        return nil
    }

    private func upsert(_ candidate: DiscoveredTV) {
        if let existingIndex = discoveredTVs.firstIndex(where: {
            $0.ipAddress == candidate.ipAddress && $0.brand == candidate.brand
        }) {
            let existing = discoveredTVs[existingIndex]
            let mergedName = candidate.name.isEmpty ? existing.name : candidate.name
            let mergedModel = candidate.modelName.isEmpty ? existing.modelName : candidate.modelName
            let mergedMAC = candidate.macAddress.isEmpty ? existing.macAddress : candidate.macAddress
            discoveredTVs[existingIndex] = DiscoveredTV(
                id: existing.id,
                name: mergedName,
                ipAddress: candidate.ipAddress,
                port: candidate.port,
                brand: candidate.brand,
                modelName: mergedModel,
                macAddress: mergedMAC,
                discoverySource: candidate.discoverySource
            )
        } else {
            discoveredTVs.append(candidate)
        }
    }

    private func startBonjourBrowsers() {
        let serviceTypes: [(String, TVBrand)] = [
            ("_samsungmsf._tcp", .samsungTizen),
            ("_roku._tcp", .roku),
            ("_ecp._tcp", .roku),
            ("_lg-smart-tv._tcp", .lgWebOS),
            ("_webos._tcp", .lgWebOS),
            ("_androidtvremote2._tcp", .androidTV),
            ("_googlecast._tcp", .androidTV),
            ("_airplay._tcp", .appleTV)
        ]

        let queue = DispatchQueue(label: "com.helpfulbench.tvremote.bonjour")
        for (serviceType, brand) in serviceTypes {
            let params = NWParameters()
            params.includePeerToPeer = false
            let browser = NWBrowser(for: .bonjour(type: serviceType, domain: nil), using: params)
            browser.browseResultsChangedHandler = { [weak self] results, _ in
                for result in results {
                    guard case .service(let name, _, _, _) = result.endpoint else { continue }
                    Task { @MainActor [weak self] in
                        guard let self else { return }
                        self.resolveBonjourEndpoint(result.endpoint, serviceName: name, brand: brand)
                    }
                }
            }
            browser.start(queue: queue)
            browsers.append(browser)
        }
    }

    private func resolveBonjourEndpoint(_ endpoint: NWEndpoint, serviceName: String, brand: TVBrand) {
        guard resolvedEndpoints.insert(endpoint).inserted else { return }
        let task = Task { [weak self] in
            guard let resolvedIP = await Self.resolveEndpointToIPv4(endpoint) else { return }
            guard let self, !Task.isCancelled else { return }
            let initial = DiscoveredTV(
                name: serviceName,
                ipAddress: resolvedIP,
                port: brand.defaultPort,
                brand: brand,
                discoverySource: "Bonjour"
            )
            let enriched = await self.enrichCandidate(initial)
            if !Task.isCancelled {
                self.upsert(enriched)
            }
        }
        resolveTasks.append(task)
    }

    private func enrichCandidate(_ candidate: DiscoveredTV) async -> DiscoveredTV {
        switch candidate.brand {
        case .samsungTizen:
            if let meta = await probeSamsung(ipAddress: candidate.ipAddress) {
                return meta
            }
        case .roku:
            if let meta = await probeRoku(ipAddress: candidate.ipAddress) {
                return meta
            }
        default:
            break
        }
        return candidate
    }

    private func probeSamsung(ipAddress: String) async -> DiscoveredTV? {
        guard let url = URL(string: "http://\(ipAddress):8001/api/v2/") else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 2.0
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            if let meta = SamsungTizenClient.parseDeviceInfo(data) {
                return DiscoveredTV(
                    name: meta.name,
                    ipAddress: ipAddress,
                    port: meta.supportsTokenAuth ? 8002 : 8001,
                    brand: .samsungTizen,
                    modelName: meta.modelName,
                    macAddress: meta.macAddress,
                    discoverySource: "LAN API"
                )
            }
        } catch {
            return nil
        }
        return nil
    }

    private func probeRoku(ipAddress: String) async -> DiscoveredTV? {
        guard let url = RokuECPClient.deviceInfoURL(ipAddress: ipAddress, port: 8060) else { return nil }
        var request = URLRequest(url: url)
        request.timeoutInterval = 2.0
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            if let xml = String(data: data, encoding: .utf8),
               let meta = RokuECPClient.parseDeviceInfoXML(xml) {
                return DiscoveredTV(
                    name: meta.friendlyName,
                    ipAddress: ipAddress,
                    port: 8060,
                    brand: .roku,
                    modelName: meta.modelName,
                    macAddress: meta.macAddress,
                    discoverySource: "Roku ECP"
                )
            }
        } catch {
            return nil
        }
        return nil
    }

    private func probeTCPPort(ipAddress: String, port: UInt16) async -> Bool {
        let queue = DispatchQueue(label: "com.helpfulbench.tvremote.probe.\(UUID().uuidString)")
        let endpointPort = NWEndpoint.Port(rawValue: port) ?? .any
        let conn = NWConnection(host: NWEndpoint.Host(ipAddress), port: endpointPort, using: .tcp)

        return await withCheckedContinuation { continuation in
            var done = false
            let timeout = DispatchWorkItem {
                guard !done else { return }
                done = true
                conn.cancel()
                continuation.resume(returning: false)
            }
            queue.asyncAfter(deadline: .now() + 1.5, execute: timeout)

            conn.stateUpdateHandler = { state in
                guard !done else { return }
                switch state {
                case .ready:
                    done = true
                    timeout.cancel()
                    conn.cancel()
                    continuation.resume(returning: true)
                case .failed, .cancelled:
                    done = true
                    timeout.cancel()
                    continuation.resume(returning: false)
                default:
                    break
                }
            }
            conn.start(queue: queue)
        }
    }

    private static func resolveEndpointToIPv4(_ endpoint: NWEndpoint) async -> String? {
        let queue = DispatchQueue(label: "com.helpfulbench.tvremote.resolve.\(UUID().uuidString)")
        let conn = NWConnection(to: endpoint, using: .tcp)

        return await withCheckedContinuation { continuation in
            var done = false
            let timeout = DispatchWorkItem {
                guard !done else { return }
                done = true
                conn.cancel()
                continuation.resume(returning: nil)
            }
            queue.asyncAfter(deadline: .now() + 2.0, execute: timeout)

            conn.stateUpdateHandler = { state in
                guard !done else { return }
                switch state {
                case .ready:
                    done = true
                    timeout.cancel()
                    var resolved: String? = nil
                    if case .hostPort(let host, _) = conn.currentPath?.remoteEndpoint,
                       case .ipv4(let addr) = host {
                        let raw = "\(addr)"
                        resolved = raw.split(separator: "%").first.map(String.init)
                    }
                    conn.cancel()
                    continuation.resume(returning: resolved)
                case .failed, .cancelled:
                    done = true
                    timeout.cancel()
                    continuation.resume(returning: nil)
                default:
                    break
                }
            }
            conn.start(queue: queue)
        }
    }

    private static func performSSDPSearch(timeoutSeconds: Double) async -> [DiscoveredTV] {
        let searchTask = Task.detached(priority: .utility) { () -> [DiscoveredTV] in
            let fd = Darwin.socket(AF_INET, SOCK_DGRAM, IPPROTO_UDP)
            guard fd >= 0 else { return [] }
            defer { Darwin.close(fd) }

            var yes: Int32 = 1
            setsockopt(fd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

            var tv = timeval(tv_sec: 0, tv_usec: 400_000)
            setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, socklen_t(MemoryLayout<timeval>.size))

            var addr = sockaddr_in()
            addr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = AppConstants.ssdpPort.bigEndian
            guard inet_pton(AF_INET, AppConstants.ssdpMulticastHost, &addr.sin_addr) == 1 else {
                return []
            }

            let queries = [
                "roku:ecp",
                "urn:samsung.com:device:RemoteControlReceiver:1",
                "urn:lge-com:service:webos-second-screen:1",
                "ssdp:all"
            ]

            for st in queries {
                let message =
                    "M-SEARCH * HTTP/1.1\r\n" +
                    "HOST: 239.255.255.250:1900\r\n" +
                    "MAN: \"ssdp:discover\"\r\n" +
                    "MX: 2\r\n" +
                    "ST: \(st)\r\n\r\n"
                if let bytes = message.data(using: .utf8) {
                    bytes.withUnsafeBytes { rawBuf in
                        guard let base = rawBuf.baseAddress else { return }
                        var dest = addr
                        withUnsafePointer(to: &dest) { ptr in
                            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                                _ = Darwin.sendto(fd, base, rawBuf.count, 0, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                            }
                        }
                    }
                }
            }

            var results: [DiscoveredTV] = []
            var seenKeys = Set<String>()
            let deadline = Date().addingTimeInterval(timeoutSeconds)
            var buffer = [UInt8](repeating: 0, count: 4096)

            while Date() < deadline && !Task.isCancelled {
                var senderAddr = sockaddr_in()
                var senderLen = socklen_t(MemoryLayout<sockaddr_in>.size)
                let count = withUnsafeMutablePointer(to: &senderAddr) { ptr in
                    ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                        Darwin.recvfrom(fd, &buffer, buffer.count, 0, saPtr, &senderLen)
                    }
                }

                if count > 0 {
                    let data = Data(buffer[0..<count])
                    if let payload = String(data: data, encoding: .utf8) {
                        var ipBuffer = [CChar](repeating: 0, count: Int(INET_ADDRSTRLEN))
                        var inAddr = senderAddr.sin_addr
                        inet_ntop(AF_INET, &inAddr, &ipBuffer, socklen_t(INET_ADDRSTRLEN))
                        let senderIP = String(cString: ipBuffer)

                        if let tv = parseSSDPResponse(payload, sourceIP: senderIP) {
                            let dedupKey = "\(tv.brand.rawValue):\(tv.ipAddress)"
                            if !seenKeys.contains(dedupKey) {
                                seenKeys.insert(dedupKey)
                                results.append(tv)
                            }
                        }
                    }
                }
            }

            return results
        }
        return await withTaskCancellationHandler {
            await searchTask.value
        } onCancel: {
            searchTask.cancel()
        }
    }

    // MARK: - Pure Static SSDP Parser (Unit-Testable)

    nonisolated public static func parseSSDPResponse(_ rawResponse: String, sourceIP: String) -> DiscoveredTV? {
        let lines = rawResponse
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: true)

        var headers: [String: String] = [:]
        for line in lines {
            guard let colonIndex = line.firstIndex(of: ":") else { continue }
            let key = line[..<colonIndex].trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let value = line[line.index(after: colonIndex)...].trimmingCharacters(in: .whitespacesAndNewlines)
            if !key.isEmpty && !value.isEmpty {
                headers[key] = value
            }
        }

        let st = (headers["st"] ?? "").lowercased()
        let usn = (headers["usn"] ?? "").lowercased()
        let server = (headers["server"] ?? "").lowercased()
        let location = headers["location"] ?? ""

        let hostIP: String
        if let locationURL = URL(string: location),
           let host = locationURL.host,
           LANHostValidator.isValidLANTargetHost(host) {
            hostIP = host
        } else {
            hostIP = sourceIP.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        guard LANHostValidator.isValidLANTargetHost(hostIP) else { return nil }

        let combined = "\(st) \(usn) \(server) \(location.lowercased())"
        if combined.contains("roku") {
            return DiscoveredTV(
                name: "Roku TV",
                ipAddress: hostIP,
                port: 8060,
                brand: .roku,
                discoverySource: "SSDP"
            )
        }
        if combined.contains("samsung") || combined.contains("remotecontrolreceiver") {
            return DiscoveredTV(
                name: "Samsung Smart TV",
                ipAddress: hostIP,
                port: 8002,
                brand: .samsungTizen,
                discoverySource: "SSDP"
            )
        }
        if combined.contains("lge") || combined.contains("webos") {
            return DiscoveredTV(
                name: "LG webOS TV",
                ipAddress: hostIP,
                port: 3000,
                brand: .lgWebOS,
                discoverySource: "SSDP"
            )
        }
        return nil
    }
}
