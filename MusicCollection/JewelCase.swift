//
//  JewelCase.swift
//  MusicCollection
//
//  A CD jewel case drawn from five flat faces (front, spine, top, right and
//  bottom) that share one 3D rotation and one camera, so their edges always meet.
//

import QuartzCore
import SwiftUI

struct JewelCase: View {
    let art: Image
    let spineTitle: String
    /// Device roll in radians (positive turns the left edge toward the viewer).
    var roll: Double
    /// Device pitch in radians.
    var pitch: Double
    /// Overrides the tilt fed to the shimmer shader. Used by Reduce Motion to
    /// keep a faint shimmer while the case itself stays still.
    var shimmerTilt: CGSize? = nil

    // Real jewel case: 142 × 125 × 10.4 mm, scaled 2×.
    private let w: CGFloat = 284
    private let h: CGFloat = 250
    private let d: CGFloat = 21

    // MARK: - Rotation

    /// Yaw, clamped so the case only turns slightly.
    private var r: Double { clamp(roll * 0.6, limit: 0.35) }
    /// Pitch, clamped and inverted so tilting the top away tips the case back.
    private var p: Double { clamp(-pitch * 0.6, limit: 0.35) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Side faces first so the front draws over them. Each side is shown
            // only while it is turned toward the viewer.
            spine
                .frame(width: d, height: h)
                .projectionEffect(ProjectionTransform(spineTransform))
                .opacity(r > 0 ? 1 : 0)

            edge(depthAxis: .horizontal, angle: r)
                .frame(width: d, height: h)
                .projectionEffect(ProjectionTransform(rightTransform))
                .opacity(r < 0 ? 1 : 0)

            edge(depthAxis: .vertical, angle: p)
                .frame(width: w, height: d)
                .projectionEffect(ProjectionTransform(topTransform))
                .opacity(p < 0 ? 1 : 0)

            edge(depthAxis: .vertical, angle: p)
                .frame(width: w, height: d)
                .projectionEffect(ProjectionTransform(bottomTransform))
                .opacity(p > 0 ? 1 : 0)

            front
                .frame(width: w, height: h)
                .projectionEffect(ProjectionTransform(frontTransform))
        }
        .frame(width: w, height: h)
    }

    // MARK: - Faces

    private var front: some View {
        HStack(spacing: 0) {
            hinge
                .frame(width: w - h, height: h)

            art
                .resizable()
                .scaledToFill()
                .frame(width: h, height: h)
                .clipped()
        }
        .overlay(plasticLayer(edgeBrightness: 0.35))
        .colorEffect(
            ShaderLibrary.shimmer(
                .float2(Float(w), Float(h)),
                .float2(Float(shimmerTilt?.width ?? CGFloat(r)), Float(shimmerTilt?.height ?? CGFloat(p)))
            )
        )
    }

    /// The clear molded hinge with the dark tray showing through.
    private var hinge: some View {
        ZStack(alignment: .leading) {
            Color.black.opacity(0.75)

            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { _ in
                    LinearGradient(
                        colors: [.white.opacity(0), .white.opacity(0.45), .white.opacity(0)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 2)
                }
            }
            .padding(.leading, 7)
        }
    }

    private var spine: some View {
        ZStack {
            Color(white: 0.92)

            Text(spineTitle.uppercased())
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.black)
                .lineLimit(1)
                .fixedSize()
                .rotationEffect(.degrees(90))
        }
        .frame(width: d, height: h)
        .clipped()
        .brightness(shade(r))
        .overlay(plasticLayer(edgeBrightness: 0.6))
    }

    /// A clear plastic edge seen side-on: the lid and base with the tray
    /// between them. Symmetric, so it reads the same from either direction.
    /// - Parameters:
    ///   - depthAxis: The axis of the face that runs from the front of the case to the back.
    ///   - angle: The rotation that turns this face toward the viewer, for shading.
    private func edge(depthAxis: Axis, angle: Double) -> some View {
        // Light, frosted plastic close to the spine's white, with a soft gray
        // band for the tray so the edge still reads as layered.
        let plastic = Color(white: 0.9)
        let seam = Color(white: 1.0)
        let tray = Color(white: 0.74)

        return LinearGradient(
            stops: [
                .init(color: plastic, location: 0),
                .init(color: plastic, location: 0.26),
                .init(color: seam, location: 0.29),
                .init(color: tray, location: 0.32),
                .init(color: tray, location: 0.68),
                .init(color: seam, location: 0.71),
                .init(color: plastic, location: 0.74),
                .init(color: plastic, location: 1),
            ],
            startPoint: depthAxis == .horizontal ? .leading : .top,
            endPoint: depthAxis == .horizontal ? .trailing : .bottom
        )
        .brightness(shade(angle))
        .overlay(plasticLayer(edgeBrightness: 0.6))
    }

    /// Darker when a side is barely visible, brighter as it turns toward the viewer.
    private func shade(_ angle: Double) -> Double {
        -0.25 * (1 - sin(abs(angle)) * 2.5)
    }

    /// Glossy plastic: a sliding glare gradient plus a lit 1pt edge.
    private func plasticLayer(edgeBrightness: Double) -> some View {
        ZStack {
            LinearGradient(
                colors: [.white.opacity(0.22), .clear, .white.opacity(0.08)],
                startPoint: UnitPoint(x: 0 - r * 1.5, y: 0 - p * 1.5),
                endPoint: UnitPoint(x: 1 - r * 1.5, y: 1 - p * 1.5)
            )
            Rectangle()
                .strokeBorder(Color(white: edgeBrightness), lineWidth: 1)
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
    }

    // MARK: - 3D transforms

    /// Ry(r) then Rx(p), shared by both faces.
    private var objectRotation: CATransform3D {
        combine(
            CATransform3DMakeRotation(r, 0, 1, 0),
            CATransform3DMakeRotation(p, 1, 0, 0)
        )
    }

    /// Perspective about the origin, then move the origin to the center of the frame.
    private var camera: CATransform3D {
        var perspective = CATransform3DIdentity
        perspective.m34 = -1 / 900
        return combine(perspective, CATransform3DMakeTranslation(w / 2, h / 2, 0))
    }

    /// Center the front face on the origin and push it forward by half the depth.
    private var frontTransform: CATransform3D {
        combine(
            CATransform3DMakeTranslation(-w / 2, -h / 2, d / 2),
            objectRotation,
            camera
        )
    }

    /// Center the spine, swing it 90° to face left, and slide it to the left edge.
    ///
    /// The angle is -π/2 rather than +π/2: in Core Animation's row-vector math,
    /// -π/2 keeps the spine's outward side facing out (local x 0→d maps to
    /// z -d/2→+d/2, back to front), so the text reads correctly instead of mirrored.
    private var spineTransform: CATransform3D {
        combine(
            CATransform3DMakeTranslation(-d / 2, -h / 2, 0),
            CATransform3DMakeRotation(-.pi / 2, 0, 1, 0),
            CATransform3DMakeTranslation(-w / 2, 0, 0),
            objectRotation,
            camera
        )
    }

    /// The mirror image of the spine: +π/2 swings the face to look right
    /// (local x 0→d maps to z +d/2→-d/2, front to back), then it slides to the right edge.
    private var rightTransform: CATransform3D {
        combine(
            CATransform3DMakeTranslation(-d / 2, -h / 2, 0),
            CATransform3DMakeRotation(.pi / 2, 0, 1, 0),
            CATransform3DMakeTranslation(w / 2, 0, 0),
            objectRotation,
            camera
        )
    }

    /// Tip the face +π/2 about x so it looks up (y points down in SwiftUI), with
    /// its lower edge at the front, then slide it to the top edge.
    private var topTransform: CATransform3D {
        combine(
            CATransform3DMakeTranslation(-w / 2, -d / 2, 0),
            CATransform3DMakeRotation(.pi / 2, 1, 0, 0),
            CATransform3DMakeTranslation(0, -h / 2, 0),
            objectRotation,
            camera
        )
    }

    /// Tip the face -π/2 about x so it looks down, with its upper edge at the
    /// front, then slide it to the bottom edge.
    private var bottomTransform: CATransform3D {
        combine(
            CATransform3DMakeTranslation(-w / 2, -d / 2, 0),
            CATransform3DMakeRotation(-.pi / 2, 1, 0, 0),
            CATransform3DMakeTranslation(0, h / 2, 0),
            objectRotation,
            camera
        )
    }
}

// MARK: - Animation

extension JewelCase: Animatable {
    /// Lets springs interpolate roll and pitch so every frame rebuilds a valid transform.
    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(roll, pitch) }
        set {
            roll = newValue.first
            pitch = newValue.second
        }
    }
}

// MARK: - Helpers

/// Combines transforms in order: the first one listed is applied first.
private func combine(_ transforms: CATransform3D...) -> CATransform3D {
    transforms.reduce(CATransform3DIdentity, CATransform3DConcat)
}

private func clamp(_ value: Double, limit: Double) -> Double {
    min(max(value, -limit), limit)
}

#Preview("Spine and top") {
    JewelCase(art: Image("albumArt"), spineTitle: "Artist — Album Title", roll: 0.4, pitch: 0.1)
        .padding(40)
        .background(Color(white: 0.08))
}

#Preview("Right and bottom") {
    JewelCase(art: Image("albumArt"), spineTitle: "Artist — Album Title", roll: -0.4, pitch: -0.3)
        .padding(40)
        .background(Color(white: 0.08))
}
