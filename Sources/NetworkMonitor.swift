import Foundation
import Darwin

// MARK: - 网络字节计数（64 位、按接口独立追踪）

struct NetCounters: Equatable {
    var rx: UInt64 = 0
    var tx: UInt64 = 0
}

/// 校验物理网卡名称：必须为 "en" 后跟 1 个或多个 ASCII 数字（如 en0、en12）
@inline(__always)
func isPhysicalInterfaceName(_ bytes: UnsafeBufferPointer<UInt8>) -> Bool {
    guard bytes.count >= 3,
          bytes[0] == UInt8(ascii: "e"),
          bytes[1] == UInt8(ascii: "n") else { return false }
    for i in 2..<bytes.count {
        let b = bytes[i]
        if b < UInt8(ascii: "0") || b > UInt8(ascii: "9") { return false }
    }
    return true
}

@inline(__always)
func isPhysicalInterfaceName(_ name: String) -> Bool {
    let utf8 = Array(name.utf8)
    return utf8.withUnsafeBufferPointer { isPhysicalInterfaceName($0) }
}

final class NetworkSampler {
    private var buffer: [UInt8] = []
    private var prevByInterface: [String: NetCounters] = [:]
    private var hasBaseline = false

    /// 计算两个快照之间的安全增量：
    /// - 仅对前后两次都存在的接口计算增量，避免网卡插拔/开关产生 GB/s 假峰值
    /// - 若驱动重置计数器导致 cur < prev，增量按 0 处理
    static func computeDelta(prev: [String: NetCounters], cur: [String: NetCounters]) -> NetCounters {
        var delta = NetCounters()
        for (iface, c) in cur {
            guard let p = prev[iface] else { continue }
            if c.rx >= p.rx {
                delta.rx &+= (c.rx - p.rx)
            }
            if c.tx >= p.tx {
                delta.tx &+= (c.tx - p.tx)
            }
        }
        return delta
    }

    func resetBaseline() {
        prevByInterface.removeAll(keepingCapacity: true)
        hasBaseline = false
    }

    /// 采集本次周期相对上次的字节增量；首帧或唤醒重置后返回 0
    func sampleDelta() -> NetCounters {
        let cur = readPerInterfaceCounters()
        defer {
            prevByInterface = cur
            hasBaseline = true
        }
        guard hasBaseline else { return NetCounters() }
        return Self.computeDelta(prev: prevByInterface, cur: cur)
    }

    /// 使用 sysctl NET_RT_IFLIST2 读取真 64 位链路层计数器（if_data64），仅统计活动物理网卡（en*）
    func readPerInterfaceCounters() -> [String: NetCounters] {
        var result: [String: NetCounters] = [:]
        var mib: [Int32] = [CTL_NET, PF_ROUTE, 0, 0, NET_RT_IFLIST2, 0]
        var len = 0

        if buffer.isEmpty {
            guard sysctl(&mib, 6, nil, &len, nil, 0) == 0, len > 0 else { return result }
            buffer = [UInt8](repeating: 0, count: len + 512)
        }

        var succeeded = false
        for _ in 0..<3 {
            var actualLen = buffer.count
            if sysctl(&mib, 6, &buffer, &actualLen, nil, 0) == 0 {
                len = actualLen
                succeeded = true
                break
            }
            if errno == ENOMEM {
                guard sysctl(&mib, 6, nil, &len, nil, 0) == 0, len > 0 else { return result }
                buffer = [UInt8](repeating: 0, count: len + 512)
            } else {
                return result
            }
        }
        guard succeeded else { return result }

        let hdrSize = MemoryLayout<if_msghdr2>.size
        let sdlMinSize = MemoryLayout<sockaddr_dl>.size
        guard let sdlDataOffset = MemoryLayout<sockaddr_dl>.offset(of: \.sdl_data),
              len >= 4 else { return result }

        let requiredFlags = Int32(IFF_UP | IFF_RUNNING)

        buffer.withUnsafeBytes { raw in
            guard let base = raw.baseAddress else { return }
            var off = 0
            while off + 4 <= len {
                let msgLen = Int(base.advanced(by: off).assumingMemoryBound(to: UInt16.self).pointee)
                let msgType = Int32(base.advanced(by: off + 3).assumingMemoryBound(to: UInt8.self).pointee)
                guard msgLen >= 4, off + msgLen <= len else { break }
                defer { off += msgLen }

                guard msgType == RTM_IFINFO2, msgLen >= hdrSize else { continue }
                let hdr = base.advanced(by: off).assumingMemoryBound(to: if_msghdr2.self).pointee
                let flags = Int32(hdr.ifm_flags)
                guard (flags & requiredFlags) == requiredFlags,
                      (flags & Int32(IFF_LOOPBACK)) == 0 else { continue }
                guard msgLen >= hdrSize + sdlMinSize else { continue }

                let sdlPtr = base.advanced(by: off + hdrSize).assumingMemoryBound(to: sockaddr_dl.self)
                let sdl = sdlPtr.pointee
                let nlen = Int(sdl.sdl_nlen)
                guard sdl.sdl_family == UInt8(AF_LINK),
                      nlen > 0,
                      hdrSize + sdlDataOffset + nlen <= msgLen else { continue }

                let namePtr = UnsafeRawPointer(sdlPtr)
                    .advanced(by: sdlDataOffset)
                    .assumingMemoryBound(to: UInt8.self)
                let nameBuf = UnsafeBufferPointer(start: namePtr, count: nlen)
                guard isPhysicalInterfaceName(nameBuf) else { continue }

                let name = String(decoding: nameBuf, as: UTF8.self)
                let rx = hdr.ifm_data.ifi_ibytes
                let tx = hdr.ifm_data.ifi_obytes
                if var existing = result[name] {
                    existing.rx &+= rx
                    existing.tx &+= tx
                    result[name] = existing
                } else {
                    result[name] = NetCounters(rx: rx, tx: tx)
                }
            }
        }
        return result
    }
}

// MARK: - 格式化

func formatSpeed(_ bytesPerSec: Double) -> String {
    guard bytesPerSec.isFinite, bytesPerSec > 0 else { return "0 KB/s" }
    let units = ["KB", "MB", "GB"]
    // 最小单位是 KB；不足 0.5 KB/s 四舍五入后显示 0 KB/s
    var value = bytesPerSec / 1024.0
    var idx = 0
    // 四舍五入后达到 1024 就进位，避免出现 "1024 KB/s"
    while value >= 1023.5 && idx < units.count - 1 {
        value /= 1024.0
        idx += 1
    }
    if idx == 0 && value < 0.5 {
        return "0 KB/s"
    }
    // KB 不显示小数；MB/GB 在 100 以下保留一位小数，三位数以上不显示
    if idx > 0 && value < 99.95 {
        return String(format: "%.1f %@/s", value, units[idx])
    }
    return String(format: "%.0f %@/s", value, units[idx])
}
