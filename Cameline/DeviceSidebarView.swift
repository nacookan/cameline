import SwiftUI

struct DeviceSidebar: View {
    var body: some View {
        VSplitView {
            CameraPane()
                .frame(minHeight: 150)

            MicrophonePane()
                .frame(minHeight: 130)
        }
        .background(Color(nsColor: .controlBackgroundColor))
    }
}

private struct CameraPane: View {
    @EnvironmentObject private var viewModel: CamelineViewModel

    var body: some View {
        VStack(spacing: 0) {
            CameraSidebarControls()

            Divider()

            List {
                Button {
                    viewModel.selectOffCamera()
                } label: {
                    CameraOffRow(isSelected: viewModel.isCameraOff)
                }
                .buttonStyle(.plain)

                if viewModel.cameras.isEmpty {
                    Text(L10n.text("message.no_cameras_found"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(viewModel.cameras) { camera in
                        Button {
                            viewModel.selectCamera(id: camera.id)
                        } label: {
                            CameraRow(camera: camera, isSelected: viewModel.selectedCameraID == camera.id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.sidebar)
            .background(InitialSidebarFocusSetter())
        }
    }
}

private struct MicrophonePane: View {
    @EnvironmentObject private var viewModel: CamelineViewModel

    var body: some View {
        VStack(spacing: 0) {
            List {
                Button {
                    viewModel.selectOffMicrophone()
                } label: {
                    MicrophoneOffRow(isSelected: viewModel.isMicrophoneOff)
                }
                .buttonStyle(.plain)

                Button {
                    viewModel.selectDefaultMicrophone()
                } label: {
                    DefaultMicrophoneRow(
                        defaultName: viewModel.defaultMicrophoneName,
                        isSelected: viewModel.isDefaultMicrophoneSelected
                    )
                }
                .buttonStyle(.plain)

                if viewModel.microphones.isEmpty {
                    Text(L10n.text("message.no_microphones_found"))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 8)
                } else {
                    ForEach(viewModel.microphones) { microphone in
                        Button {
                            viewModel.selectMicrophone(id: microphone.id)
                        } label: {
                            MicrophoneRow(microphone: microphone, isSelected: viewModel.selectedMicrophoneID == microphone.id)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .listStyle(.sidebar)

            Divider()

            MicrophoneSidebarControls()
        }
    }
}

private struct CameraSidebarControls: View {
    @EnvironmentObject private var viewModel: CamelineViewModel

    var body: some View {
        HStack(spacing: 10) {
            QualitySegmentedControl(selection: $viewModel.quality)

            Spacer(minLength: 8)

            ChromeIconButton(
                systemImage: "arrow.left.and.right",
                help: L10n.text("common.mirror"),
                isActive: viewModel.isMirrored
            ) {
                viewModel.toggleMirroring()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

private struct MicrophoneSidebarControls: View {
    @EnvironmentObject private var viewModel: CamelineViewModel

    var body: some View {
        HStack {
            Spacer(minLength: 0)

            ChromeIconButton(
                systemImage: viewModel.isLevelMeterEnabled ? "equal.circle.fill" : "equal.circle",
                help: viewModel.isLevelMeterEnabled ? L10n.text("help.hide_level_meter") : L10n.text("help.show_level_meter"),
                isActive: viewModel.isLevelMeterEnabled
            ) {
                viewModel.toggleLevelMeterVisibility()
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(.bar)
    }
}

struct QualitySegmentedControl: View {
    @Binding var selection: CameraQuality

    var body: some View {
        HStack(spacing: 4) {
            ForEach(CameraQuality.allCases) { quality in
                Button {
                    selection = quality
                } label: {
                    Text(quality.title)
                        .font(.system(size: 13, weight: .semibold))
                        .lineLimit(1)
                        .frame(width: 58, height: 28)
                        .foregroundStyle(selection == quality ? .primary : .secondary)
                        .background {
                            if selection == quality {
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(CamelineColors.activeSelection)
                            }
                        }
                }
                .buttonStyle(.plain)
                .focusable(false)
                .contentShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                .help(quality.title)
            }
        }
        .padding(3)
        .background {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor).opacity(0.72))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor).opacity(0.65), lineWidth: 1)
        }
        .help(L10n.text("help.preview_quality"))
    }
}
