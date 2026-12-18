//
//  Motion.swift
//  MusicCollection
//
//  Publishes smoothed device tilt (roll and pitch, in radians) relative to
//  however the user was holding the phone when updates started.
//

import CoreMotion
import Observation

@MainActor
@Observable
final class Motion {
    /// Smoothed roll (rotation about the device's long axis), in radians.
    private(set) var roll: Double = 0
    /// Smoothed pitch (rotation about the device's short axis), in radians.
    private(set) var pitch: Double = 0

    /// False on the Simulator and on hardware without a gyroscope.
    var isAvailable: Bool { manager.isDeviceMotionAvailable }

    @ObservationIgnored private let manager = CMMotionManager()
    /// The attitude captured on the first update; later attitudes are measured relative to it.
    @ObservationIgnored private var reference: CMAttitude?

    /// Low-pass factor: how far each update moves toward the new reading.
    private let smoothing = 0.15

    init() {
        manager.deviceMotionUpdateInterval = 1.0 / 60.0
    }

    func start() {
        guard manager.isDeviceMotionAvailable, !manager.isDeviceMotionActive else { return }

        // Delivered on the main queue, so it is safe to touch main-actor state.
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated {
                self?.handle(motion)
            }
        }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
        reference = nil
    }

    private func handle(_ motion: CMDeviceMotion) {
        let attitude = motion.attitude

        // The first reading defines "neutral".
        guard let reference else {
            reference = attitude
            return
        }

        // Make the attitude relative to the neutral pose.
        attitude.multiply(byInverseOf: reference)

        roll += (attitude.roll - roll) * smoothing
        pitch += (attitude.pitch - pitch) * smoothing
    }
}
