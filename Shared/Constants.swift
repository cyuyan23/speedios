import Foundation

enum AppConstants {
    /// Change these three values together if you use your own Apple Developer account / bundle IDs.
    static let appGroupIdentifier = "group.com.v2rayn.ios"
    static let providerBundleIdentifier = "com.v2rayn.ios.PacketTunnel"
    static let tunnelLocalizedDescription = "V2rayN iOS"

    /// Tunnel network settings.
    static let tunnelAddress = "10.8.0.2"
    static let tunnelSubnetMask = "255.255.255.255"
    static let dnsServers = ["1.1.1.1", "8.8.8.8", "223.5.5.5"]

    /// Persistence file name inside Application Support / App Group container.
    static let stateFileName = "v2rayn-state.json"

    /// Default demo mode. In demo mode the tunnel does NOT take over the default route,
    /// so a missing proxy core will not black-hole all traffic on a real device.
    static let defaultDemoMode = true
}
