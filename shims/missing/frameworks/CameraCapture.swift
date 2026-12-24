// View.onCameraCaptureEvent (iOS 18): the volume buttons or Camera Control as a shutter. iOS 16 has no such events, so the
// view is only passed on.
import AVKit
import SwiftUI

extension View {
    public func onCameraCaptureEvent(isEnabled: Bool = true, action: @escaping (AVCaptureEvent) -> Void) -> some View { self }
    public func onCameraCaptureEvent(isEnabled: Bool = true, primaryAction: @escaping (AVCaptureEvent) -> Void,
                                     secondaryAction: @escaping (AVCaptureEvent) -> Void) -> some View { self }
}
