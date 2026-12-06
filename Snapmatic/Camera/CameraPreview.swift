//
//  CameraPreview.swift
//  Snapmatic
//

import SwiftUI
import UIKit

final class CameraPreviewFrames: ObservableObject {
    @Published var image: UIImage?
}

struct CameraPreview: View {
    @ObservedObject var frames: CameraPreviewFrames

    var body: some View {
        if let image = frames.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFill()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .clipped()
        } else {
            Color.black
        }
    }
}
