import AVFoundation
import SwiftUI

// MARK: - Camera

struct CameraSpecsView: View {
    let cameraID: String

    var body: some View {
        DeviceSpecsPopover(
            specs: activeSpecs(),
            formatsHeader: L10n.text("specs.supported_formats"),
            formatRows: allFormatRows()
        )
    }

    private func activeSpecs() -> [(String, String)] {
        guard let device = AVCaptureDevice(uniqueID: cameraID) else { return [] }
        var items: [(String, String)] = []
        let format = device.activeFormat
        let desc = format.formatDescription

        let dim = CMVideoFormatDescriptionGetDimensions(desc)
        items.append((L10n.text("specs.resolution"), "\(dim.width) × \(dim.height)"))

        let subtype = CMFormatDescriptionGetMediaSubType(desc)
        items.append((L10n.text("specs.format"), fourCCString(subtype)))

        let dur = device.activeVideoMinFrameDuration
        if dur.isNumeric, dur.value > 0, dur.timescale > 0 {
            let fps = Double(dur.timescale) / Double(dur.value)
            items.append((L10n.text("specs.frame_rate"), fpsString(fps)))
        }

        let ranges = format.videoSupportedFrameRateRanges
        if let lo = ranges.map(\.minFrameRate).min(),
           let hi = ranges.map(\.maxFrameRate).max() {
            let value = lo == hi ? fpsString(hi) : "\(fpsString(lo)) – \(fpsString(hi))"
            items.append((L10n.text("specs.supported_fps"), value))
        }

        if !device.modelID.isEmpty {
            items.append((L10n.text("specs.model_id"), device.modelID))
        }

        return items
    }

    private func allFormatRows() -> [(String, String, String)] {
        guard let device = AVCaptureDevice(uniqueID: cameraID) else { return [] }
        var seen = Set<String>()
        var rows: [(String, String, String)] = []

        for format in device.formats {
            let desc = format.formatDescription
            let dim = CMVideoFormatDescriptionGetDimensions(desc)
            let subtype = CMFormatDescriptionGetMediaSubType(desc)
            let codec = fourCCString(subtype)

            let ranges = format.videoSupportedFrameRateRanges
            let lo = ranges.map(\.minFrameRate).min() ?? 0
            let hi = ranges.map(\.maxFrameRate).max() ?? 0
            let fpsRange = lo == hi ? fpsString(hi) : "\(fpsString(lo)) – \(fpsString(hi))"

            let key = "\(dim.width)x\(dim.height):\(codec):\(fpsRange)"
            guard seen.insert(key).inserted else { continue }

            rows.append(("\(dim.width) × \(dim.height)", codec, fpsRange))
        }

        return rows.sorted {
            if $0.0 != $1.0 { return $0.0 > $1.0 }
            return $0.2 > $1.2
        }
    }

    private func fourCCString(_ value: FourCharCode) -> String {
        let bytes: [UInt8] = [
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8)  & 0xFF),
            UInt8( value        & 0xFF),
        ]
        return String(bytes: bytes, encoding: .ascii)?
            .trimmingCharacters(in: .whitespaces) ?? "\(value)"
    }

    private func fpsString(_ fps: Double) -> String {
        fps.truncatingRemainder(dividingBy: 1) == 0
            ? "\(Int(fps)) fps"
            : String(format: "%.4g fps", fps)
    }
}

// MARK: - Microphone

struct MicrophoneSpecsView: View {
    enum Source {
        case uniqueID(String)
        case systemDefault
    }
    let source: Source

    var body: some View {
        DeviceSpecsPopover(
            specs: activeSpecs(),
            formatsHeader: L10n.text("specs.supported_formats"),
            formatRows: allFormatRows()
        )
    }

    private func device() -> AVCaptureDevice? {
        switch source {
        case .uniqueID(let id): return AVCaptureDevice(uniqueID: id)
        case .systemDefault:    return AVCaptureDevice.default(for: .audio)
        }
    }

    private func activeSpecs() -> [(String, String)] {
        guard let device = device() else { return [] }
        var items: [(String, String)] = []
        let desc = device.activeFormat.formatDescription

        if let ptr = CMAudioFormatDescriptionGetStreamBasicDescription(desc) {
            let b = ptr.pointee

            if b.mSampleRate > 0 {
                items.append((L10n.text("specs.sample_rate"), hzString(b.mSampleRate)))
            }

            let ch = Int(b.mChannelsPerFrame)
            items.append((L10n.text("specs.channels"), channelLabel(ch)))

            if b.mBitsPerChannel > 0 {
                items.append((L10n.text("specs.bit_depth"), "\(b.mBitsPerChannel) bit"))
            }
        }

        if !device.modelID.isEmpty {
            items.append((L10n.text("specs.model_id"), device.modelID))
        }

        return items
    }

    private func allFormatRows() -> [(String, String, String)] {
        guard let device = device() else { return [] }
        var seen = Set<String>()
        var rows: [(String, String, String)] = []

        for format in device.formats {
            let desc = format.formatDescription
            guard let ptr = CMAudioFormatDescriptionGetStreamBasicDescription(desc) else { continue }
            let b = ptr.pointee

            let hz = b.mSampleRate
            let ch = Int(b.mChannelsPerFrame)
            let bits = Int(b.mBitsPerChannel)

            let key = "\(hz):\(ch):\(bits)"
            guard seen.insert(key).inserted else { continue }

            let bitStr = bits > 0 ? "\(bits) bit" : "–"
            rows.append((hzString(hz), channelLabel(ch), bitStr))
        }

        return rows.sorted { $0.0 > $1.0 }
    }

    private func hzString(_ hz: Double) -> String {
        let n = Int(hz)
        return n >= 1000
            ? "\(n / 1000),\(String(format: "%03d", n % 1000)) Hz"
            : "\(n) Hz"
    }

    private func channelLabel(_ ch: Int) -> String {
        switch ch {
        case 1:  return L10n.text("specs.mono")
        case 2:  return L10n.text("specs.stereo")
        default: return "\(ch)ch"
        }
    }
}

// MARK: - Popover shell

private struct DeviceSpecsPopover: View {
    let specs: [(String, String)]
    let formatsHeader: String
    let formatRows: [(String, String, String)]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if specs.isEmpty && formatRows.isEmpty {
                Text(L10n.text("specs.unavailable"))
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(20)
            } else {
                if !specs.isEmpty {
                    Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 5) {
                        ForEach(specs, id: \.0) { key, value in
                            GridRow {
                                Text(key)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                    .gridColumnAlignment(.trailing)
                                Text(value)
                                    .font(.callout)
                                    .textSelection(.enabled)
                            }
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 14)
                }

                if !formatRows.isEmpty {
                    Divider()

                    Text("\(formatsHeader)  (\(formatRows.count))")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 16)
                        .padding(.top, 10)
                        .padding(.bottom, 4)

                    ScrollView {
                        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 3) {
                            ForEach(Array(formatRows.enumerated()), id: \.offset) { _, row in
                                GridRow {
                                    Text(row.0).font(.callout).gridColumnAlignment(.trailing)
                                    Text(row.1).font(.callout).foregroundStyle(.secondary)
                                    Text(row.2).font(.callout).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)
                    }
                    .frame(maxHeight: 200)
                }
            }
        }
        .frame(minWidth: 300)
    }
}
