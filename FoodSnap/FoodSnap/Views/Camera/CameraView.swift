import SwiftUI
import AVFoundation

struct CameraView: View {

    @StateObject private var vm    = CameraViewModel()
    @StateObject private var tagVM = TaggingViewModel()
    @EnvironmentObject private var dataStore: DataStore

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            if vm.hasPermission {
                cameraPreview
            } else {
                permissionDeniedView
            }

            if vm.hasPermission {
                VStack {
                    topControls
                    Spacer()
                    bottomControls
                }
            }
        }
        .task { await vm.setup() }
        .onDisappear { vm.stopSession() }
        .fullScreenCover(isPresented: $vm.showTaggingSheet) {
            if let image = vm.capturedImage {
                PhotoTaggingView(image: image, tagVM: tagVM)
                    .environmentObject(dataStore)
            }
        }
        .onChange(of: vm.showTaggingSheet) { _, showing in
            if showing, let image = vm.capturedImage {
                Task { await tagVM.analyzePhoto(image) }
            }
        }
    }

    // MARK: - Subviews

    private var cameraPreview: some View {
        CameraPreviewView(session: vm.captureSession)
            .ignoresSafeArea()
            .overlay(viewfinderOverlay)
    }

    private var viewfinderOverlay: some View {
        ZStack {
            // Rule-of-thirds grid (subtle)
            VStack(spacing: 0) {
                ForEach(0..<3) { _ in
                    HStack(spacing: 0) {
                        ForEach(0..<3) { _ in
                            Rectangle().stroke(Color.white.opacity(0.15), lineWidth: 0.5)
                        }
                    }
                }
            }

            // Corner brackets
            GeometryReader { geo in
                let w = geo.size.width * 0.65
                let h = geo.size.height * 0.55
                let x = (geo.size.width - w) / 2
                let y = (geo.size.height - h) / 2
                CornerBrackets(rect: CGRect(x: x, y: y, width: w, height: h))
            }
        }
    }

    private var topControls: some View {
        HStack {
            // Flash toggle
            Button { cycleFlash() } label: {
                Image(systemName: flashIcon)
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
            Spacer()
            // Zoom indicator
            Text(String(format: "%.1fx", vm.zoomFactor))
                .font(.caption.bold())
                .foregroundColor(.white)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(Capsule().fill(Color.black.opacity(0.4)))
            Spacer()
            // Flip camera
            Button { vm.flipCamera() } label: {
                Image(systemName: "camera.rotate.fill")
                    .font(.title2)
                    .foregroundColor(.white)
                    .frame(width: 44, height: 44)
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 12)
    }

    private var bottomControls: some View {
        VStack(spacing: 0) {
            // Shutter button
            Button {
                vm.takePicture()
            } label: {
                ZStack {
                    Circle()
                        .fill(Color.white)
                        .frame(width: 78, height: 78)
                    Circle()
                        .stroke(Color.white.opacity(0.7), lineWidth: 3)
                        .frame(width: 90, height: 90)
                    if vm.isCapturing {
                        ProgressView().tint(.black)
                    }
                }
            }
            .disabled(vm.isCapturing)
            .padding(.bottom, 32)
        }
        .padding(.bottom, 24)
    }

    private var permissionDeniedView: some View {
        VStack(spacing: 16) {
            Image(systemName: "camera.fill")
                .font(.system(size: 64))
                .foregroundColor(.white.opacity(0.4))
            Text("Camera Access Needed")
                .font(.title3.bold())
                .foregroundColor(.white)
            Text(vm.errorMessage ?? "Enable camera access in Settings to snap your food.")
                .font(.subheadline)
                .foregroundColor(.white.opacity(0.7))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 40)
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            .buttonStyle(.borderedProminent)
        }
    }

    // MARK: - Helpers

    private var flashIcon: String {
        switch vm.flashMode {
        case .auto: return "bolt.badge.automatic.fill"
        case .on:   return "bolt.fill"
        case .off:  return "bolt.slash.fill"
        @unknown default: return "bolt.fill"
        }
    }

    private func cycleFlash() {
        switch vm.flashMode {
        case .auto: vm.flashMode = .on
        case .on:   vm.flashMode = .off
        case .off:  vm.flashMode = .auto
        @unknown default: vm.flashMode = .auto
        }
    }
}

// MARK: - Corner brackets overlay shape

struct CornerBrackets: View {
    let rect: CGRect
    let length: CGFloat = 22
    let lineWidth: CGFloat = 3

    var body: some View {
        ZStack {
            // TL
            Path { p in
                p.move(to: CGPoint(x: rect.minX + length, y: rect.minY))
                p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
                p.addLine(to: CGPoint(x: rect.minX, y: rect.minY + length))
            }
            .stroke(Color.white, lineWidth: lineWidth)

            // TR
            Path { p in
                p.move(to: CGPoint(x: rect.maxX - length, y: rect.minY))
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + length))
            }
            .stroke(Color.white, lineWidth: lineWidth)

            // BL
            Path { p in
                p.move(to: CGPoint(x: rect.minX, y: rect.maxY - length))
                p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
                p.addLine(to: CGPoint(x: rect.minX + length, y: rect.maxY))
            }
            .stroke(Color.white, lineWidth: lineWidth)

            // BR
            Path { p in
                p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - length))
                p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
                p.addLine(to: CGPoint(x: rect.maxX - length, y: rect.maxY))
            }
            .stroke(Color.white, lineWidth: lineWidth)
        }
    }
}
