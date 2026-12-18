//
//  ContentView.swift
//  MusicCollection
//
//  Home screen: one jewel case that tilts with the device.
//

import SwiftUI

struct ContentView: View {
    @State private var motion = Motion()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Tilt driven by dragging, used when device motion is unavailable (Simulator).
    @State private var dragTilt: CGSize = Self.launchTilt

    /// DEBUG only: `DEBUG_ART` names a different asset for the cover.
    private static var artName: String {
        #if DEBUG
        return ProcessInfo.processInfo.environment["DEBUG_ART"] ?? "whitePony"
        #else
        return "whitePony"
        #endif
    }

    /// DEBUG only: start tilted, for screenshots, by setting the environment
    /// variable `DEBUG_TILT` to "roll,pitch" in radians, e.g. "0.4,-0.2".
    private static var launchTilt: CGSize {
        #if DEBUG
        let parts = (ProcessInfo.processInfo.environment["DEBUG_TILT"] ?? "")
            .split(separator: ",")
            .compactMap { Double($0) }
        guard parts.count == 2 else { return .zero }
        return CGSize(width: parts[0], height: parts[1])
        #else
        return .zero
        #endif
    }

    /// Pixels of drag per radian of tilt.
    private let dragScale: CGFloat = 300

    var body: some View {
        ZStack {
            Color(white: 0.07)
                .ignoresSafeArea()

            JewelCase(
                art: Image(Self.artName),
                spineTitle: "Artist — Album Title",
                roll: reduceMotion ? 0 : tilt.width,
                pitch: reduceMotion ? 0 : tilt.height,
                // With Reduce Motion the case stays still, but a faint shimmer remains.
                shimmerTilt: reduceMotion
                    ? CGSize(width: tilt.width * 0.1, height: tilt.height * 0.1)
                    : nil
            )
            .shadow(color: .black.opacity(0.55), radius: 24, x: 0, y: 18)
        }
        .contentShape(Rectangle())
        .gesture(dragFallback, including: motion.isAvailable ? .none : .all)
        .onAppear { motion.start() }
        .onDisappear { motion.stop() }
    }

    /// Current tilt as (roll, pitch) in radians, from the device or from dragging.
    private var tilt: CGSize {
        motion.isAvailable
            ? CGSize(width: motion.roll, height: motion.pitch)
            : dragTilt
    }

    private var dragFallback: some Gesture {
        DragGesture()
            .onChanged { value in
                dragTilt = CGSize(
                    width: value.translation.width / dragScale,
                    height: value.translation.height / dragScale
                )
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.5, dampingFraction: 0.6)) {
                    dragTilt = .zero
                }
            }
    }
}

#Preview {
    ContentView()
}
