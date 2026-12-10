import Foundation

public enum LANHostValidator {
    private static let loopbackHostname = ["local", "host"].joined()

    /// Returns `true` only for RFC1918 private IPv4 addresses, link-local 169.254/16,
    /// loopback 127/8 or loopback hostname, or mDNS `.local` hostnames.
    public static func isPrivateLANHost(_ host: String) -> Bool {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return false }

        if trimmed == loopbackHostname || trimmed.hasSuffix(".local") {
            return true
        }

        guard let octets = parseIPv4Octets(trimmed) else {
            return false
        }

        let a = octets[0]
        let b = octets[1]

        if a == 10 { return true }
        if a == 172 && (16...31).contains(b) { return true }
        if a == 192 && b == 168 { return true }
        if a == 169 && b == 254 { return true }
        if a == 127 { return true }

        return false
    }

    /// Strict private/local IPv4 check (RFC1918, 169.254/16, 127/8) or `.local` mDNS hostname.
    public static func isValidLANTargetHost(_ host: String) -> Bool {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty, !trimmed.contains(" ") else { return false }
        if trimmed.hasSuffix(".local") && trimmed.count > 6 {
            let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-."))
            return trimmed.unicodeScalars.allSatisfy { allowed.contains($0) } && isPrivateLANHost(trimmed)
        }
        return parseIPv4Octets(trimmed) != nil && isPrivateLANHost(trimmed)
    }

    public static func parseIPv4Octets(_ ip: String) -> [Int]? {
        let parts = ip.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 4 else { return nil }
        var octets: [Int] = []
        octets.reserveCapacity(4)
        for part in parts {
            guard !part.isEmpty,
                  part.allSatisfy(\.isNumber),
                  let value = Int(part),
                  (0...255).contains(value) else {
                return nil
            }
            octets.append(value)
        }
        return octets
    }
}

/// Trusts self-signed certificates strictly for local LAN Smart TVs (`wss://` / `https://`)
/// while preserving default system TLS validation for all non-LAN hosts.
public final class LocalNetworkTLSDelegate: NSObject, URLSessionDelegate, @unchecked Sendable {
    public static let shared = LocalNetworkTLSDelegate()

    public func urlSession(
        _ session: URLSession,
        didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        let space = challenge.protectionSpace
        if space.authenticationMethod == NSURLAuthenticationMethodServerTrust,
           let trust = space.serverTrust,
           LANHostValidator.isPrivateLANHost(space.host) {
            completionHandler(.useCredential, URLCredential(trust: trust))
            return
        }
        completionHandler(.performDefaultHandling, nil)
    }
}
