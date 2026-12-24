import Foundation
#if canImport(Darwin)
import Darwin
#elseif canImport(Glibc)
import Glibc
#endif

/// Checks that an ad host resolves via DNS without requesting the marketplace page itself.
internal protocol HostResolver: Sendable {
    func canResolve(host: String) -> Bool
}

internal struct DnsHostResolver: HostResolver {
    static let shared = DnsHostResolver()

    func canResolve(host: String) -> Bool {
        let trimmed = host.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        var hints = addrinfo()
        hints.ai_family = AF_UNSPEC
        hints.ai_socktype = SOCK_STREAM

        var infoPtr: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo(trimmed, nil, &hints, &infoPtr)
        if let infoPtr {
            freeaddrinfo(infoPtr)
        }
        return status == 0
    }
}
