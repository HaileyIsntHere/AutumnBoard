//
//  DeviceManager.swift
//  AutumnBoard (from SideStore)
//
//  Created by Brandon (spidy123222) on 4/6/25.
//

import Foundation
import Darwin
import Combine
import UIKit
import OSLog
import IDevice
import Network

// I've had a bunch of swift async issues as some things aren't Sendable and i've kinda been ignoring them
// but i've decided to fix them

enum Connection {
    case noInternet
    case cellular
    case loopbackable
}

extension String: @retroactive LocalizedError {
    public var errorDescription: String? { return self }
}

struct GenericDMError: Sendable, Equatable, Error {
    var message: String

    init(_ message: String) {
        self.message = message
    }
}

/*
 int32_t code;
 int32_t sub_code;
 const char *message;
 */
struct IdeviceErrorWrapper: Sendable, Equatable, Error {
    var code: Int32
    var subCode: Int32
    var message: String
    
    
    init(code: Int32, sub_code: Int32, message: String) {
        self.code = code
        self.subCode = sub_code
        self.message = message
    }
    
    init(_ error: IdeviceFfiError) {
        self.code = error.code
        self.subCode = error.sub_code
        self.message = error.message.string
    }
    
    
    init(_ pointer: UnsafeMutablePointer<IdeviceFfiError>?) {
        guard let error = pointer?.pointee else {
            self = Self.unknown
            return
        }
        
        self.code = error.code
        self.subCode = error.sub_code
        self.message = error.message.string
    }
    
    func toError() -> IdeviceFfiError {
        .init(code: code, sub_code: subCode, message: strdup(message))
    }
    
    func toPointer() -> UnsafeMutablePointer<IdeviceFfiError>? {
        var err = toError()
        return .init(&err)
    }
    
    static var unknown: IdeviceErrorWrapper {
        .init(code: -1, sub_code: -1, message: "Unknown Error")
    }
    
    static var pairingFileNotFound: IdeviceErrorWrapper {
        .init(code: -1, sub_code: 0, message: "Pairing file not found.")
    }
    
    static var success: IdeviceErrorWrapper? {
        nil
    }
}

typealias IdevicePairingFile = OpaquePointer
typealias IdeviceProviderHandle = OpaquePointer
typealias CoreDeviceProxyHandle = OpaquePointer
typealias LockdownClientHandle = OpaquePointer
typealias HeartbeatClientHandle = OpaquePointer
typealias AdapterHandle = OpaquePointer
typealias RemoteServerHandle = OpaquePointer
typealias ProcessControlHandle = OpaquePointer
typealias DebugProxyHandle = OpaquePointer
typealias InstallationProxyClientHandle = OpaquePointer
typealias AfcClientHandle = OpaquePointer
typealias AfcFileHandle = OpaquePointer
typealias MisagentClientHandle = OpaquePointer
typealias RsdHandshakeHandle = OpaquePointer
typealias ReadWriteOpaque = OpaquePointer

typealias IdeviceErrorCode = UnsafeMutablePointer<IdeviceFfiError>?

let IdeviceSuccess: IdeviceErrorCode = nil

let DefaultRPPORT: UInt16 = 49152

// C + Swift Interop Shenanigans
class ProgressWrapper {
    let handler: (UInt64, UnsafeMutableRawPointer?) -> Void
    init(_ handler: @escaping (UInt64, UnsafeMutableRawPointer?) -> Void) {
        self.handler = handler
    }
    func progressHandler(_ progress: UInt64) {
        handler(progress, nil)
    }
}


final class DeviceManager: ObservableObject {
    // Pairing File
    let pairingFile: URL = .pairingFileURL
    
    // Other
    @Published var heartbeatReady: Bool = false
    @Published var heartbeatError: IdeviceFfiError? = nil
    @Published var installing: Bool = false
    
    var deviceIP: String {
        "10.7.0.1"
    }
    
    // Shared
    var provider: IdeviceProviderHandle?
    
    // Remote Pairing
    var adapter: AdapterHandle?
    var handshake: RsdHandshakeHandle?
    
    var usingRemotePairing: Bool {
        if #available(iOS 17.4, *) { return true }
        return false
    }
    
    var heartbeatThread: Thread?
    @Published var installProgress: Double = 0
    private var logger = Logger(subsystem: Bundle.main.bundleIdentifier ?? "DeviceManager", category: "DeviceManager")
    static var shared = DeviceManager()
    
    @Published var currentConnection: Connection = .noInternet
    let queue = DispatchQueue(label: "NetworkMonitor")
    
    private init() {
        let logPath = URL.documentsDirectory.appendingPathComponent("idevice-logs.txt").path
        let cString = strdup(logPath)
        defer { free(cString) }
        #if DEBUG
        idevice_init_logger(Debug, Debug, cString)
        #else
        idevice_init_logger(Disabled, Debug, cString)
        #endif
        
        startMonitoring()
    }
    
    func startMonitoring() {
        let monitor = NWPathMonitor()

        monitor.pathUpdateHandler = { path in
            self.networkStatus(from: path)
        }

        monitor.start(queue: queue)
    }

    private func networkStatus(from path: NWPath)  {
        Task { @MainActor in
            if path.status == .satisfied {
                if path.usesInterfaceType(.cellular) {
                    currentConnection = .cellular
                } else {
                    currentConnection = .loopbackable
                }
            } else {
                currentConnection = .noInternet
            }
        }

    }
    
    func getDeviceUDID() async -> String? {
        do {
            return try await getUDIDFromLockdown()
        } catch {
            print("error getting udid from lockdown: \(error)")
        }
        
        guard let data = try? Data(contentsOf: pairingFile),
              let plist = try? PropertyListSerialization.propertyList(from: data, options: [], format: nil) as? [String: Any] else {
            return nil
        }
        
        return plist["UDID"] as? String
    }
    
    
    func startHeartbeat(_ completion: @escaping (Error?) -> Void) {
        if usingRemotePairing {
            Task {
                do {
                    try await setupRemotePairingTunnel()
                    completion(.none)
                } catch { completion(IdeviceErrorWrapper.unknown) }
            }
            return
        }
        
        heartbeatThread = Thread {
            self.establishHeartbeat { err in
                completion(err)
            }
        }
        
        guard let heartbeatThread else {
            return
        }
        
        heartbeatThread.qualityOfService = .background
        heartbeatThread.name = "idevice-heartbeat"
        heartbeatThread.start()
    }
    
    func setupRemotePairingTunnel() async throws {
        var addr = sockaddr_in()
        memset(&addr, 0, MemoryLayout<sockaddr_in>.size)
        addr.sin_family = sa_family_t(AF_INET)
        
        addr.sin_port = CFSwapInt16HostToBig(DefaultRPPORT)
        
        guard inet_pton(AF_INET, deviceIP, &addr.sin_addr) == 1 else {
            throw GenericDMError("Invalid IP address for heartbeat connection.")
        }
        
        guard FileManager.default.fileExists(atPath: self.pairingFile.path) else {
            throw GenericDMError("No Pairing File.")
        }
        
        await MainActor.run {
            self.heartbeatReady = false
        }
        
        var pairingFile: IdevicePairingFile?
        let err = rp_pairing_file_read(self.pairingFile.path, &pairingFile)
        if err != IdeviceSuccess {
            logger.error("Failed to read pairing file: \(String(cString: err!.pointee.message))")
            throw GenericDMError("Failed to read pairing file: \(String(cString: err!.pointee.message))")
        }
        
        var newAdapter: AdapterHandle?
        var newHandshake: RsdHandshakeHandle?
        
        let result = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { ptr in
                tunnel_create_rppairing(
                    ptr,
                    socklen_t(MemoryLayout<sockaddr_in>.size),
                    "StosDebug",
                    pairingFile,
                    nil,
                    nil,
                    &newAdapter,
                    &newHandshake
                )
            }
        }
        
        if let result {
            throw IdeviceErrorWrapper(result)
        }
        
        let adapter = newAdapter
        let handshake = newHandshake
        DispatchQueue.main.async {
            self.adapter = adapter
            self.handshake = handshake
            self.heartbeatReady = true
        }
    }
    
    func getUDIDFromLockdown() async throws -> String {
        var lockdownClient: LockdownClientHandle?
        
        var lockdownError: IdeviceErrorCode
        if usingRemotePairing {
            guard let adapter, let handshake else { throw GenericDMError("not connected") }
            lockdownError = lockdownd_connect_rsd(adapter, handshake, &lockdownClient)
            if let err = lockdownError {
                throw err.pointee.message.string
            }
        } else {
            guard let provider else { throw GenericDMError("not connected") }
            lockdownError = lockdownd_connect(provider, &lockdownClient)
            if lockdownError != IdeviceSuccess {
                throw GenericDMError("Failed to connect to lockdownd: \(String(cString: lockdownError!.pointee.message)) (code: \(lockdownError!.pointee.code))")
            }
            
            
            var pairingFile: IdevicePairingFile?
            let err = idevice_pairing_file_read(self.pairingFile.path, &pairingFile)
            if err != IdeviceSuccess {
                throw GenericDMError("Failed to read pairing file: \(String(cString: err!.pointee.message))")
            }
            
            lockdownError = lockdownd_start_session(lockdownClient, pairingFile)
            if lockdownError != IdeviceSuccess {
                lockdownd_client_free(lockdownClient)
                throw GenericDMError("Failed to start lockdown session: \(String(cString: lockdownError!.pointee.message)) (code: \(lockdownError!.pointee.code))")
            }
        }
        
        var resultPlist: UnsafeMutableRawPointer? = nil
        lockdownError = lockdownd_get_value(lockdownClient, "UniqueDeviceID", nil, &resultPlist)
        if lockdownError != IdeviceSuccess {
            lockdownd_client_free(lockdownClient)
            throw GenericDMError("Failed to start lockdown client: \(String(cString: lockdownError!.pointee.message)) (code: \(lockdownError!.pointee.code))")
        }
        
        guard let deviceId = resultPlist else { throw GenericDMError("Failed to get plist") }
        let deviceIdArray = deviceId.assumingMemoryBound(to: plist_t?.self)
        
        var cString: UnsafeMutablePointer<CChar>?
        plist_get_string_val(deviceIdArray, &cString);
        guard let cString else { throw GenericDMError("Failed to get device id") }
        
        return String(cString: cString)
    }

    func startServer(_ port: UInt16 = 8080) -> () -> Void {
        let s = socket(AF_INET, SOCK_STREAM, 0)

        var yes: Int32 = 1
        setsockopt(s, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

        var addr = sockaddr_in(
            sin_len: UInt8(MemoryLayout<sockaddr_in>.size),
            sin_family: sa_family_t(AF_INET),
            sin_port: port.bigEndian,
            sin_addr: in_addr(s_addr: INADDR_ANY),
            sin_zero: (0,0,0,0,0,0,0,0)
        )

        withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                _ = bind(s, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }

        listen(s, 128)

        let resp = "HTTP/1.1 200 OK\r\nContent-Length: 2\r\n\r\nOK"
        var running: Int32 = 1

        Thread {
            while running == 1 {
                let c = accept(s, nil, nil)
                if c >= 0 {
                    _ = resp.withCString { send(c, $0, strlen($0), 0) }
                    close(c)
                }
            }
            close(s)
            return
        }.start()
        
        return {
            running = 0
            shutdown(s, SHUT_RDWR)
        }
    }
    
    func connectedToVPN() async -> Bool {
        // We can assume that the defaultVPNIPAddress would always be loopback, if not we can just check for lockdownd. If this becomes an issue later, oops -stossy11
        if deviceIP != Constants.defaultVPNIPAddress {
            // In my testing, it's relatively easy to check if we have a connection to a device by checking if we can create a connection to lockdown as the port is always open afaik, even if it refuses connection after the fact. -stossy11
            
            return await checkPortOpen(ip: deviceIP, port: UInt16(LOCKDOWN_PORT))
        } else {
            let stop = startServer()
            defer { stop() }
            
            let response = try? await URLSession.shared.data(from: URL(string: "http://\(deviceIP):8080")!)
            
            return response?.0.count == 2
        }
    }
    
    func checkPortOpen(ip: String, port: UInt16, timeout: TimeInterval = 3.0) async -> Bool {
        return await withCheckedContinuation { continuation in
            let host = NWEndpoint.Host(ip)
            let nwPort = NWEndpoint.Port(integerLiteral: port)
            let connection = NWConnection(host: host, port: nwPort, using: .tcp)
            
            var isResumed = false
            let resumeOnce: (Bool) -> Void = { result in
                if !isResumed {
                    isResumed = true
                    connection.cancel()
                    continuation.resume(returning: result)
                }
            }
            
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    resumeOnce(true)
                case .failed, .cancelled:
                    resumeOnce(false)
                default:
                    break
                }
            }
            
            connection.start(queue: .global())
            
            DispatchQueue.global().asyncAfter(deadline: .now() + timeout) {
                resumeOnce(false)
            }
        }
    }

    func establishHeartbeat(_ completion: @escaping (IdeviceErrorWrapper?) -> Void) {
        if provider == nil {
            var addr = sockaddr_in()
            memset(&addr, 0, MemoryLayout<sockaddr_in>.size)
            addr.sin_family = sa_family_t(AF_INET)
            addr.sin_port = CFSwapInt16HostToBig(UInt16(LOCKDOWN_PORT))
            
            guard inet_pton(AF_INET, deviceIP, &addr.sin_addr) == 1 else {
                logger.error("Invalid IP address for heartbeat connection")
                completion(.unknown)
                return
            }
            
            guard FileManager.default.fileExists(atPath: self.pairingFile.path) else {
                completion(.pairingFileNotFound)
                return
            }
            
            

            var pairingFile: IdevicePairingFile?
            let err = idevice_pairing_file_read(self.pairingFile.path, &pairingFile)
            if err != IdeviceSuccess {
                logger.error("Failed to read pairing file: \(String(cString: err!.pointee.message))")
                completion(.init(err))
                return
            }
        
            withUnsafePointer(to: &addr) {
                $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                    print(deviceIP)
                    let providerError = idevice_tcp_provider_new(sockaddrPointer, pairingFile, "SS-Provider", &provider)
                    if providerError != IdeviceSuccess {
                        self.heartbeatError = err?.pointee
                        logger.error("Failed to create TCP provider: \(String(describing: providerError))")
                        completion(.init(providerError))
                        return
                    }
                }
            }
        }
        
        var heartbeatClient: HeartbeatClientHandle?
        
        let heartbeatError = heartbeat_connect(provider, &heartbeatClient)
        if heartbeatError != IdeviceSuccess {
            if heartbeatError?.pointee.code != -1 {
                self.heartbeatError = heartbeatError?.pointee
                logger.error("Failed to start heartbeat client: \(String(cString: heartbeatError!.pointee.message)) (code: \(heartbeatError!.pointee.code))")
            }
            provider = nil
            completion(.init(heartbeatError))
            return
        }

        completion(.success)
        
        var currentInterval: UInt64 = 15

        while true {
            var newInterval: UInt64 = 0

            let err = heartbeat_get_marco(heartbeatClient, currentInterval + 5, &newInterval)
            if err != IdeviceSuccess {
                logger.error("Heartbeat get marco failed: \(String(describing: err?.pointee)), \(err?.pointee.message.string ?? "")")
                DispatchQueue.main.async {
                    self.heartbeatError = err?.pointee
                    self.heartbeatReady = false
                }
                heartbeat_client_free(heartbeatClient)
                lbStartHB()
                return
            }

            currentInterval = newInterval + 1

            let sendErr = heartbeat_send_polo(heartbeatClient)
            if sendErr != IdeviceSuccess {
                logger.error("Heartbeat send polo failed: \(String(describing: sendErr))")
                DispatchQueue.main.async {
                    self.heartbeatError = err?.pointee
                    self.heartbeatReady = false
                }
                heartbeat_client_free(heartbeatClient)
                lbStartHB()
                return
            }
            
            DispatchQueue.main.async {
                self.heartbeatError = nil
                self.heartbeatReady = true
            }
        }
    }

    
    func listApps(gettaskallow: Bool = false) throws -> [ThemeApp] {
        var client: InstallationProxyClientHandle? = nil
        let error = usingRemotePairing ? installation_proxy_connect_rsd(adapter, handshake, &client) : installation_proxy_connect(provider, &client)
        if let error = error?.pointee {
            throw IdeviceErrorWrapper(error)
        }
        defer { installation_proxy_client_free(client) }

        var resultPlist: UnsafeMutableRawPointer? = nil
        var resultCount: Int = 0
        let getAppsError = installation_proxy_get_apps(client, nil, nil, 0, &resultPlist, &resultCount)
        if let getAppsError = getAppsError, getAppsError != IdeviceSuccess {
            throw IdeviceErrorWrapper(getAppsError)
        }

        guard let appsPointer = resultPlist else { return [] }
        let appsArray = appsPointer.assumingMemoryBound(to: plist_t?.self)

        var apps: [ThemeApp] = []

        for i in 0..<resultCount {
            guard let app = appsArray[i] else { continue }

            if gettaskallow {
                guard
                    let entitlements = plist_dict_get_item(app, "Entitlements"),
                    let getTaskNode = plist_dict_get_item(entitlements, "get-task-allow")
                else { continue }

                var isAllowed: UInt8 = 0
                plist_get_bool_val(getTaskNode, &isAllowed)
                if isAllowed == 0 { continue }
            }

            guard let bidNode = plist_dict_get_item(app, "CFBundleIdentifier") else { continue }
            var bidC: UnsafeMutablePointer<CChar>? = nil
            plist_get_string_val(bidNode, &bidC)
            guard let bidCString = bidC, bidCString[0] != 0 else {
                free(bidC)
                continue
            }
            let bundleID = String(cString: bidCString)
            free(bidC)
            
            let urlTypes = plist_dict_get_item(app, "CFBundleURLTypes")

            var appName = "Unknown"
            if let nameNode = plist_dict_get_item(app, "CFBundleName") {
                var nameC: UnsafeMutablePointer<CChar>? = nil
                plist_get_string_val(nameNode, &nameC)
                if let nameCString = nameC, nameCString[0] != 0 {
                    appName = String(cString: nameCString)
                }
                free(nameC)
            }
            
            var urlScheme: String? = nil
            if let schemeNode = plist_dict_get_item(app, "CFBundleURLTypes") {
                var schemeC: UnsafeMutablePointer<CChar>? = nil
                if let urlType = plist_array_get_item(schemeNode, 0) {
                    if let urlSchemes = plist_dict_get_item(urlType, "CFBundleURLSchemes") {
                        if let firstScheme = plist_array_get_item(urlSchemes, 0) {
                            plist_get_string_val(firstScheme, &schemeC)
                            if let schemeCString = schemeC, schemeCString[0] != 0 {
                                urlScheme = String(cString: schemeCString)
                            }
                        }
                    }
                }
                free(schemeC)
            }

            let newApp = ThemeApp(name: appName, bundle: bundleID, urlScheme: urlScheme)
            apps.append(newApp)
        }

        return apps
    }

    func lbStartHB() {
        startHeartbeat { er in
            DispatchQueue.main.async {
                self.heartbeatReady = er == nil
            }
            
            Task.detached {
                
                if er != nil {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    await self.lbStartHB()
                }
            }
        }
    }
}

// Extension for URL.documentsDirectory compatibility
// you're welcome hailey lol
extension URL {
    static var documentsDirectory: URL {
        let documentDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return documentDirectory
    }
    
    static var temporaryDirectory: URL {
        let documentDirectory = FileManager.default.temporaryDirectory
        return documentDirectory
    }
}

extension UnsafeRawBufferPointer {
    var uint8Pointer: UnsafePointer<UInt8> { baseAddress!.assumingMemoryBound(to: UInt8.self) }
}

extension UnsafePointer where Pointee == CChar {
    var string: String {
        String(cString: self)
    }
}
