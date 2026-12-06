//
//  ContentView.swift
//  Snapmatic
//

import SwiftUI

enum AppRoute: Hashable {
    case camera
    case gallery
    case feed
    case home
}

struct ContentView: View {
    @StateObject private var camera = CameraEngine()
    @StateObject private var store = PhotoStore()
    @StateObject private var feedStore = SnapmaticFeedStore()
    @State private var route: AppRoute = .camera

    var body: some View {
        Group {
            switch route {
            case .camera:
                CameraScreen(camera: camera, store: store, route: $route)
            case .gallery:
                GalleryScreen(store: store, route: $route)
            case .feed:
                FeedScreen(photoStore: store, feedStore: feedStore, route: $route)
            case .home:
                PhoneHomeScreen { route = .camera }
            }
        }
        .statusBarHidden()
        .preferredColorScheme(.dark)
        .animation(.easeInOut(duration: 0.15), value: route)
    }
}
