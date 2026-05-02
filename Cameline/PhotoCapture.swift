import AVFoundation
import Foundation

enum CapturePhotoError: LocalizedError {
    case desktopUnavailable
    case outputUnavailable
    case noPhotoData

    var errorDescription: String? {
        switch self {
        case .desktopUnavailable:
            return L10n.text("error.desktop_unavailable")
        case .outputUnavailable:
            return L10n.text("error.output_unavailable")
        case .noPhotoData:
            return L10n.text("error.jpeg_data_unavailable")
        }
    }
}

final class PhotoCaptureProcessor: NSObject, AVCapturePhotoCaptureDelegate {
    private let fileURL: URL
    private let completion: (PhotoCaptureProcessor, Result<URL, Error>) -> Void

    init(fileURL: URL, completion: @escaping (PhotoCaptureProcessor, Result<URL, Error>) -> Void) {
        self.fileURL = fileURL
        self.completion = completion
    }

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if let error {
            completion(self, .failure(error))
            return
        }

        guard let data = photo.fileDataRepresentation() else {
            completion(self, .failure(CapturePhotoError.noPhotoData))
            return
        }

        do {
            try data.write(to: fileURL, options: .atomic)
            completion(self, .success(fileURL))
        } catch {
            completion(self, .failure(error))
        }
    }
}
