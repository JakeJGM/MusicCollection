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

    // Real jewel case: 142 × 125 × 10.4 mm, scaled 2×. Every measurement
    // below is in points at that scale, so 2 pt = 1 mm.
    private let w: CGFloat = 284
    private let h: CGFloat = 250
    private let d: CGFloat = 21

    /// The booklet is 120 mm square, sitting under the lid against the right edge.
    private let booklet: CGFloat = 240
    private var bookletOrigin: CGPoint { CGPoint(x: w - booklet - 5, y: (h - booklet) / 2) }
    /// The ribbed hinge strip along the left edge of the lid.
    private let hingeWidth: CGFloat = 26
    /// Thickness of the lid's clear perimeter wall, seen from the front.
    private let rim: CGFloat = 3
    /// The molded black tray, seen through clear plastic.
    private let tray = Color(white: 0.045)

    // MARK: - Rotation

    /// The furthest the case turns either way, in radians.
    private let maxTurn = 0.35
    /// Yaw, clamped so the case only turns slightly.
    private var r: Double { clamp(roll * 0.6, limit: maxTurn) }
    /// Pitch, clamped and inverted so tilting the top away tips the case back.
    private var p: Double { clamp(-pitch * 0.6, limit: maxTurn) }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // Side faces first so the front draws over them. Each side is shown
            // only while it is turned toward the viewer.
            spine
                .frame(width: d, height: h)
                .projectionEffect(ProjectionTransform(spineTransform))
                .opacity(r > 0 ? 1 : 0)

            edge(front: .leading, angle: r)
                .frame(width: d, height: h)
                .projectionEffect(ProjectionTransform(rightTransform))
                .opacity(r < 0 ? 1 : 0)

            edge(front: .bottom, angle: p)
                .frame(width: w, height: d)
                .projectionEffect(ProjectionTransform(topTransform))
                .opacity(p < 0 ? 1 : 0)

            edge(front: .top, angle: p)
                .frame(width: w, height: d)
                .projectionEffect(ProjectionTransform(bottomTransform))
                .opacity(p > 0 ? 1 : 0)

            front
                .frame(width: w, height: h)
                .projectionEffect(ProjectionTransform(frontTransform))
        }
        .frame(width: w, height: h)
    }

    // MARK: - Front

    /// Back to front: the tray, the ribbed hinge, the booklet, then the clear lid.
    private var front: some View {
        ZStack(alignment: .topLeading) {
            tray

            hinge
                .frame(width: hingeWidth, height: h - rim * 2)
                .offset(x: rim, y: rim)

            bookletView
                .offset(x: bookletOrigin.x, y: bookletOrigin.y)

            lid
        }
        .frame(width: w, height: h)
        .compositingGroup()
        .colorEffect(
            ShaderLibrary.lidGlare(
                .float2(Float(w), Float(h)),
                .float2(Float(shimmerTilt?.width ?? CGFloat(r)), Float(shimmerTilt?.height ?? CGFloat(p)))
            )
        )
    }

    /// The printed booklet: a cut paper edge and a soft shadow on the tray,
    /// with the lid lifting its blacks slightly.
    private var bookletView: some View {
        art
            .resizable()
            .scaledToFill()
            .frame(width: booklet, height: booklet)
            .clipped()
            .overlay(Color.white.opacity(0.025))
            .overlay(Rectangle().strokeBorder(.white.opacity(0.14), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.7), radius: 1.2, x: 0, y: 0.4)
    }

    /// Fine vertical ribs molded into the lid over the spine. Each rib has a
    /// lit flank and a shadowed flank; the light side swaps as the case turns.
    private var hinge: some View {
        let lit = 0.07 + 0.2 * max(0, r) / maxTurn
        let shaded = 0.07 + 0.2 * max(0, -r) / maxTurn

        return Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.075)))

            let ribSpacing: CGFloat = 1.5
            var x: CGFloat = 0.5
            while x < size.width - 0.5 {
                context.fill(
                    Path(CGRect(x: x, y: 0, width: 0.5, height: size.height)),
                    with: .color(.white.opacity(lit))
                )
                context.fill(
                    Path(CGRect(x: x + 0.5, y: 0, width: 0.5, height: size.height)),
                    with: .color(.white.opacity(shaded * 0.5))
                )
                context.fill(
                    Path(CGRect(x: x + 1.0, y: 0, width: 0.5, height: size.height)),
                    with: .color(.black.opacity(0.45))
                )
                x += ribSpacing
            }
        }
    }

    /// The clear lid's molded details: the perimeter wall, the step where the
    /// hinge strip ends, the four tabs that hold the booklet, grip ribs along
    /// the top and bottom rims, and the latch bumps on the opening edge.
    private var lid: some View {
        Canvas { context, size in
            let bounds = CGRect(origin: .zero, size: size)
            let inner = bounds.insetBy(dx: rim, dy: rim)

            // Perimeter wall: thick clear plastic, lighter than the face.
            var wall = Path(bounds)
            wall.addRect(inner)
            context.fill(wall, with: .color(.white.opacity(0.08)), style: FillStyle(eoFill: true))
            context.stroke(Path(bounds.insetBy(dx: 0.5, dy: 0.5)), with: .color(.white.opacity(0.18)), lineWidth: 1)
            context.stroke(Path(inner), with: .color(.white.opacity(0.1)), lineWidth: 0.5)

            // The step at the end of the hinge strip.
            let step = rim + hingeWidth + 0.5
            context.stroke(
                Path { $0.move(to: CGPoint(x: step, y: rim)); $0.addLine(to: CGPoint(x: step, y: h - rim)) },
                with: .color(.white.opacity(0.28)),
                lineWidth: 0.75
            )

            // Grip ribs along the top and bottom rims, nearest the hinge.
            var ribs = Path()
            var x = step + 2
            while x < w * 0.48 {
                ribs.addRect(CGRect(x: x, y: 0.5, width: 0.4, height: rim - 0.5))
                ribs.addRect(CGRect(x: x, y: h - rim, width: 0.4, height: rim - 0.5))
                x += 1.4
            }
            context.fill(ribs, with: .color(.white.opacity(0.16)))

            // Latch bumps, seen through the lid on the opening edge.
            for y in [h * 0.2, h * 0.72] {
                context.stroke(
                    Path { $0.move(to: CGPoint(x: w - 2, y: y)); $0.addLine(to: CGPoint(x: w - 2, y: y + 30)) },
                    with: .color(.white.opacity(0.3)),
                    lineWidth: 0.5
                )
            }

            // Tabs: half-moons molded into the lid that nip the booklet's top
            // and bottom edges, each casting a faint shadow onto the print.
            let tabCenters = [bookletOrigin.x + 24, w - 5 - 24]
            for cx in tabCenters {
                for top in [true, false] {
                    let edgeY = top ? rim : h - rim
                    let reach: CGFloat = top ? 7 : -7
                    let tab = Path { path in
                        path.move(to: CGPoint(x: cx - 8, y: edgeY))
                        path.addCurve(
                            to: CGPoint(x: cx + 8, y: edgeY),
                            control1: CGPoint(x: cx - 8, y: edgeY + reach),
                            control2: CGPoint(x: cx + 8, y: edgeY + reach)
                        )
                    }
                    context.stroke(tab.offsetBy(dx: 0, dy: top ? 0.6 : -0.6), with: .color(.black.opacity(0.16)), lineWidth: 1)
                    context.fill(tab, with: .color(.white.opacity(0.1)))
                    context.stroke(tab, with: .color(.white.opacity(0.4)), lineWidth: 0.5)
                }
            }
        }
        .allowsHitTesting(false)
    }

    // MARK: - Spine and edges

    /// The spine, back (left) to front (right): the base's clear wall with the
    /// tray card's printed spine showing through it, then the lid's hinge wall.
    /// The tray card stops short of the ends, leaving clear hinge knuckles.
    private var spine: some View {
        ZStack(alignment: .topLeading) {
            edge(front: .trailing, angle: r, shaded: false)

            ZStack {
                Color(white: 0.9)

                Text(spineTitle.uppercased())
                    .font(.system(size: 7.5, weight: .semibold))
                    .tracking(0.6)
                    .foregroundStyle(Color(white: 0.08))
                    .lineLimit(1)
                    .fixedSize()
                    .rotationEffect(.degrees(90))
            }
            .frame(width: 13, height: h - 14)
            .clipped()
            // Seen through plastic: slightly hazy, with a hairline where the card folds.
            .overlay(Color.white.opacity(0.04))
            .overlay(alignment: .leading) { Color.black.opacity(0.18).frame(width: 0.5) }
            .offset(x: 2.5, y: 7)

            // Hinge knuckles at each end of the lid.
            ForEach([CGFloat(1.5), h - 6.5], id: \.self) { y in
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(.white.opacity(0.12))
                    .strokeBorder(.white.opacity(0.4), lineWidth: 0.5)
                    .frame(width: 6, height: 5)
                    .offset(x: d - 7, y: y)
            }
        }
        .frame(width: d, height: h)
        .clipped()
        .brightness(shade(r))
        .overlay(plasticLayer)
    }

    /// A clear edge seen side-on. From the front: the lid's wall, a bright
    /// seam where lid meets base, the dark tray seen through the base's wall,
    /// and the base's back corner.
    /// - Parameters:
    ///   - front: Which side of this face is nearest the front of the case.
    ///   - angle: The rotation that turns this face toward the viewer, for shading.
    ///   - shaded: Whether to apply shading and gloss here; the spine applies its own.
    private func edge(front: UnitPoint, angle: Double, shaded: Bool = true) -> some View {
        let gradient = LinearGradient(
            stops: [
                .init(color: Color(white: 0.7), location: 0),
                .init(color: Color(white: 0.24), location: 0.05),
                .init(color: Color(white: 0.17), location: 0.24),
                .init(color: Color(white: 0.62), location: 0.27),
                .init(color: Color(white: 0.1), location: 0.3),
                .init(color: Color(white: 0.06), location: 0.55),
                .init(color: Color(white: 0.09), location: 0.82),
                .init(color: Color(white: 0.24), location: 0.86),
                .init(color: Color(white: 0.13), location: 0.95),
                .init(color: Color(white: 0.55), location: 1),
            ],
            startPoint: front,
            endPoint: UnitPoint(x: 1 - front.x, y: 1 - front.y)
        )

        return gradient
            .brightness(shaded ? shade(angle) : 0)
            .overlay(shaded ? plasticLayer : nil)
    }

    /// Darker when a side is barely visible, brighter as it turns toward the viewer.
    private func shade(_ angle: Double) -> Double {
        -0.25 * (1 - sin(abs(angle)) * 2.5)
    }

    /// Gloss on a side face: a glare gradient that slides with tilt.
    private var plasticLayer: some View {
        LinearGradient(
            colors: [.white.opacity(0.2), .clear, .white.opacity(0.08)],
            startPoint: UnitPoint(x: 0 - r * 1.5, y: 0 - p * 1.5),
            endPoint: UnitPoint(x: 1 - r * 1.5, y: 1 - p * 1.5)
        )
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
