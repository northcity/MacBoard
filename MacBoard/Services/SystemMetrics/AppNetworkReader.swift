import Darwin
import Foundation

/// 使用 macOS 自带的 nettop 读取每个进程的 TCP/UDP 流量。
/// nettop 一次采样约 60ms，放在后台串行队列执行，避免阻塞界面。
final class AppNetworkReader {
    private struct Counters {
        var name: String
        var received: UInt64
        var sent: UInt64
    }

    private let queue = DispatchQueue(label: "com.chenxi.macboard.app-network", qos: .utility)
    private var previous: [Int32: Counters] = [:]
    private var previousDate: Date?

    func sample(completion: @escaping (AppNetworkRawSnapshot) -> Void) {
        queue.async { [weak self] in
            guard let self else { return }
            let snapshot = self.makeSnapshot()
            DispatchQueue.main.async {
                completion(snapshot)
            }
        }
    }

    private func makeSnapshot() -> AppNetworkRawSnapshot {
        let now = Date()
        let output = runNettop()

        if let error = output.error {
            return AppNetworkRawSnapshot(error: error, sampledAt: now)
        }

        let counters = parse(output.text ?? "")
        guard !counters.isEmpty else {
            return AppNetworkRawSnapshot(error: "没有读取到网络连接，可能当前没有应用在联网。", sampledAt: now)
        }

        let interval: TimeInterval? = previousDate.map { now.timeIntervalSince($0) }
            .flatMap { $0 > 0.2 ? $0 : nil }

        var samples: [PIDNetworkSample] = []
        for (pid, current) in counters {
            var receivedDelta: UInt64 = 0
            var sentDelta: UInt64 = 0

            if let old = previous[pid], current.received >= old.received, current.sent >= old.sent {
                receivedDelta = current.received - old.received
                sentDelta = current.sent - old.sent
            }

            let downloadRate = interval.map { Double(receivedDelta) / $0 } ?? 0
            let uploadRate = interval.map { Double(sentDelta) / $0 } ?? 0

            if current.received > 0 || current.sent > 0 || downloadRate > 0 || uploadRate > 0 {
                samples.append(
                    PIDNetworkSample(
                        pid: pid,
                        name: current.name,
                        downloadBytesPerSecond: downloadRate,
                        uploadBytesPerSecond: uploadRate,
                        downloadTotal: current.received,
                        uploadTotal: current.sent
                    )
                )
            }
        }

        previous = counters
        previousDate = now

        return AppNetworkRawSnapshot(samples: samples, sampledAt: now)
    }

    private func runNettop() -> (text: String?, error: String?) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/nettop")
        process.arguments = ["-P", "-L", "1", "-x", "-n", "-J", "bytes_in,bytes_out"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return (nil, "无法启动网络采样：\(error.localizedDescription)")
        }

        // 正常一次采样约 0.1 秒；避免异常情况下 nettop 一直挂起。
        let watchdog = DispatchWorkItem {
            if process.isRunning {
                process.terminate()
            }
        }
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 8, execute: watchdog)

        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        watchdog.cancel()

        guard process.terminationStatus == 0 else {
            return (nil, "网络采样未完成，请稍后重试。")
        }

        return (String(data: data, encoding: .utf8) ?? "", nil)
    }

    private func parse(_ output: String) -> [Int32: Counters] {
        var counters: [Int32: Counters] = [:]

        for rawLine in output.components(separatedBy: .newlines).dropFirst() {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }

            let parts = line.split(separator: ",", omittingEmptySubsequences: false)
            guard parts.count >= 3 else { continue }

            let nameAndPID = parts[0]
            guard let dot = nameAndPID.lastIndex(of: ".") else { continue }
            guard let pid = Int32(nameAndPID[nameAndPID.index(after: dot)...]) else { continue }
            guard
                let received = UInt64(parts[1].trimmingCharacters(in: .whitespaces)),
                let sent = UInt64(parts[2].trimmingCharacters(in: .whitespaces))
            else { continue }

            let name = String(nameAndPID[..<dot]).trimmingCharacters(in: .whitespaces)
            counters[pid] = Counters(
                name: name.isEmpty ? "进程 \(pid)" : name,
                received: received,
                sent: sent
            )
        }

        return counters
    }
}
