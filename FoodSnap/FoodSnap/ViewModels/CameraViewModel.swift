import Foundation
import AVFoundation
import UIKit
import SwiftUI

@MainActor
final class CameraViewModel: NSObject, ObservableObject {

    // MARK: - Published state

    @Published var captureSession    = AVCaptureSession()
    @Published var capturedImage: UIImage?
    @Published var isCapturing       = false
    @Published var isFrontCamera     = false
    @Published var flashMode: AVCaptureDevice.FlashMode = .auto
    @Published var zoomFactor: CGFloat = 1.0
    @Published var errorMessage: String?
    @Published var hasPermission     = false
    @Published var showTaggingSheet  = false

    // Output
    private var photoOutput = AVCapturePhotoOutput()
    private var photoContinuation: CheckedContinuation<UIImage?, Never>?

    // MARK: - Setup

    override init() {
        super.init()
    }

    func setup() async {
        await checkPermission()
        guard hasPermission else { return }
        await configureSession()
    }

    private func checkPermission() async {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            hasPermission = true
        case .notDetermined:
            hasPermission = await AVCaptureDevice.requestAccess(for: .video)
        default:
            hasPermission = false
            errorMessage = "Camera access denied. Please enable in Settings."
        }
    }

    private func configureSession() async {
        captureSession.beginConfiguration()
        captureSession.sessionPreset = .photo

        // Input
        guard let device = cameraDevice(front: isFrontCamera),
              let input = try? AVCaptureDeviceInput(device: device) else {
            captureSession.commitConfiguration()
            errorMessage = "Could not access camera."
            return
        }

        captureSession.inputs.forEach { captureSession.removeInput($0) }
        if captureSession.canAddInput(input) {
            captureSession.addInput(input)
        }

        // Output
        captureSession.outputs.forEach { captureSession.removeOutput($0) }
        photoOutput = AVCapturePhotoOutput()
        photoOutput.isHighResolutionCaptureEnabled = true
        if captureSession.canAddOutput(photoOutput) {
            captureSession.addOutput(photoOutput)
        }

        captureSession.commitConfiguration()

        // Start running on background thread
        Task.detached { [weak self] in
            self?.captureSession.startRunning()
        }
    }

    // MARK: - Capture photo

    func capturePhoto() async -> UIImage? {
        guard !isCapturing else { return nil }
        isCapturing = true
        defer { isCapturing = false }

        var settings = AVCapturePhotoSettings()
        settings.flashMode = flashMode

        return await withCheckedContinuation { continuation in
            photoContinuation = continuation
            photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    func takePicture() {
        Task { [weak self] in
            guard let self else { return }
            if let image = await capturePhoto() {
                capturedImage = image
                showTaggingSheet = true
            }
        }
    }

    // MARK: - Flip camera

    func flipCamera() {
        isFrontCamera.toggle()
        Task { await configureSession() }
    }

    // MARK: - Helpers

    private func cameraDevice(front: Bool) -> AVCaptureDevice? {
        let position: AVCaptureDevice.Position = front ? .front : .back
        return AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position)
    }

    func stopSession() {
        Task.detached { [captureSession] in captureSession.stopRunning() }
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraViewModel: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        Task { @MainActor in
            if let error = error {
                self.errorMessage = error.localizedDescription
                self.photoContinuation?.resume(returning: nil)
            } else if let data = photo.fileDataRepresentation(),
                      let image = UIImage(data: data) {
                self.photoContinuation?.resume(returning: image)
            } else {
                self.photoContinuation?.resume(returning: nil)
            }
            self.photoContinuation = nil
        }
    }
}
