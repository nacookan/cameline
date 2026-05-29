import SwiftUI

struct CameraOffRow: View {
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "power")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text("OFF")
                    .lineLimit(1)

                Text(L10n.text("message.no_camera_connection"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(selectionBackground)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(CamelineColors.activeSelection)
        }
    }
}

struct CameraRow: View {
    let camera: CameraInfo
    let isSelected: Bool
    @State private var showingInfo = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "web.camera")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(camera.name)
                    .lineLimit(1)

                Text(camera.positionLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if isSelected {
                Spacer(minLength: 4)
                Button {
                    showingInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(L10n.text("help.device_info"))
                .popover(isPresented: $showingInfo, arrowEdge: .trailing) {
                    CameraSpecsView(cameraID: camera.id)
                }
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(selectionBackground)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(CamelineColors.activeSelection)
        }
    }
}

struct MicrophoneOffRow: View {
    let isSelected: Bool

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "mic.slash")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text("OFF")
                    .lineLimit(1)

                Text(L10n.text("message.no_microphone_input"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(selectionBackground)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(CamelineColors.activeSelection)
        }
    }
}

struct DefaultMicrophoneRow: View {
    let defaultName: String
    let isSelected: Bool
    @State private var showingInfo = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "mic.circle")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(L10n.text("microphone.default_input"))
                    .lineLimit(1)

                Text(defaultName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if isSelected {
                Spacer(minLength: 4)
                Button {
                    showingInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(L10n.text("help.device_info"))
                .popover(isPresented: $showingInfo, arrowEdge: .trailing) {
                    MicrophoneSpecsView(source: .systemDefault)
                }
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(selectionBackground)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(CamelineColors.activeSelection)
        }
    }
}

struct MicrophoneRow: View {
    let microphone: MicrophoneInfo
    let isSelected: Bool
    @State private var showingInfo = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "mic")
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .frame(width: 20)

            VStack(alignment: .leading, spacing: 2) {
                Text(microphone.name)
                    .lineLimit(1)

                Text(microphone.typeLabel)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            if isSelected {
                Spacer(minLength: 4)
                Button {
                    showingInfo = true
                } label: {
                    Image(systemName: "info.circle")
                        .font(.system(size: 13))
                        .foregroundStyle(.secondary)
                        .frame(width: 20, height: 20)
                }
                .buttonStyle(.plain)
                .help(L10n.text("help.device_info"))
                .popover(isPresented: $showingInfo, arrowEdge: .trailing) {
                    MicrophoneSpecsView(source: .uniqueID(microphone.id))
                }
            }
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(selectionBackground)
    }

    @ViewBuilder
    private var selectionBackground: some View {
        if isSelected {
            RoundedRectangle(cornerRadius: 6)
                .fill(CamelineColors.activeSelection)
        }
    }
}
