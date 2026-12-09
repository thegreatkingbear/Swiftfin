//
// Swiftfin is subject to the terms of the Mozilla Public
// License, v2.0. If a copy of the MPL was not distributed with this
// file, you can obtain one at https://mozilla.org/MPL/2.0/.
//
// Copyright (c) 2026 Jellyfin & Jellyfin Contributors
//

import AVFoundation
import AVKit
import Defaults
import SwiftUI

struct AVVideoPlayerView: View {

    let player: AVMediaPlayer
    let layout: VideoPlayer.VideoLayout

    @ContentBuilder
    var body: some View {
        PlayerSurface(player: player)
            .frame(width: layout.renderSize.width, height: layout.renderSize.height)
            .scaleEffect(layout.renderScale)
            .offset(layout.renderOffset)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
    }

    /// The engine owns the layer so playback and PiP can continue while the surface is unmounted.
    private struct PlayerSurface: UIViewRepresentable {

        let player: AVMediaPlayer

        func makeUIView(context: Context) -> UIView {
            #if os(iOS)
            if Defaults[.VideoPlayer.externalDisplaySupport] {
                return ExternalDisplaySurfaceView(player: player)
            }
            #endif

            return SurfaceView(player: player)
        }

        func updateUIView(_ uiView: UIView, context: Context) {}
    }

    private final class SurfaceView: UIView {

        private let player: AVMediaPlayer

        init(player: AVMediaPlayer) {
            self.player = player
            super.init(frame: .zero)
            layer.addSublayer(player.playerLayer)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            player.playerLayer.frame = bounds
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()

            guard let window else { return }

            player.videoSurfaceDidMove(to: window)
        }
    }

    #if os(iOS)
    /// Hosts the video in an `AVPlayerViewController` without its playback controls.
    ///
    /// Together with `AVPlayer.usesExternalPlaybackWhileExternalScreenIsActive`, this lets the
    /// system show the video on its own on a connected external display (HDMI / USB-C display,
    /// AR glasses) instead of mirroring the device screen; a bare `AVPlayerLayer` is only mirrored.
    /// With `pauseOnBackground` off, playback continues there while the device is locked.
    /// Picture in Picture is unavailable in this mode.
    private final class ExternalDisplaySurfaceView: UIView {

        private let player: AVMediaPlayer
        private let controller = AVPlayerViewController()

        init(player: AVMediaPlayer) {
            self.player = player
            super.init(frame: .zero)

            controller.showsPlaybackControls = false
            controller.updatesNowPlayingInfoCenter = false
            controller.allowsPictureInPicturePlayback = false
            controller.player = player.player
            controller.view.backgroundColor = .clear
            addSubview(controller.view)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            fatalError("init(coder:) has not been implemented")
        }

        override func layoutSubviews() {
            super.layoutSubviews()
            controller.view.frame = bounds
        }

        override func didMoveToWindow() {
            super.didMoveToWindow()

            guard let window else {
                controller.willMove(toParent: nil)
                controller.removeFromParent()
                return
            }

            if controller.parent == nil,
               let parent = sequence(first: next, next: { $0?.next }).lazy.compactMap({ $0 as? UIViewController }).first {
                parent.addChild(controller)
                controller.didMove(toParent: parent)
            }

            player.videoSurfaceDidMove(to: window)
        }
    }
    #endif
}
