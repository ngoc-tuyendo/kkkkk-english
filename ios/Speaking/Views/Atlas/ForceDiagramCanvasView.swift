import SwiftUI

// MARK: - Animated Core Verb Physics Canvas (6 Fundamental Image Schemas)

public struct VerbPhysicsCanvasView: View {
    public let motionKind: VerbPhysicsMotionKind
    public let palette: DomainPalette
    public var animated: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(motionKind: VerbPhysicsMotionKind, palette: DomainPalette, animated: Bool = true) {
        self.motionKind = motionKind
        self.palette = palette
        self.animated = animated
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated || reduceMotion)) { timeline in
            let t: CGFloat = (!animated || reduceMotion)
                ? 0.68
                : CGFloat(0.5 - 0.5 * cos(timeline.date.timeIntervalSinceReferenceDate * 2.1))
            Canvas { ctx, size in
                ForceCanvasPrimitives.drawSubtleGrid(in: &ctx, size: size, color: palette.border.opacity(0.35))
                drawVerbPhysics(in: &ctx, size: size, t: t)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawVerbPhysics(in ctx: inout GraphicsContext, size: CGSize, t: CGFloat) {
        let w = size.width
        let h = size.height
        let cy = h * 0.52
        let solid = palette.solid
        let soft = palette.border
        let muted = AppTheme.textSubtle.opacity(0.65)

        switch motionKind {
        case .reachShift:
            // GET: hollow start circle -> dashed bridge -> solid locked target
            let startX = w * 0.20
            let endX = w * 0.78
            let curX = startX + (endX - startX) * t

            var bridge = Path()
            bridge.move(to: CGPoint(x: startX + 8, y: cy))
            bridge.addLine(to: CGPoint(x: endX - 10, y: cy))
            ctx.stroke(bridge, with: .color(soft), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [4, 4]))

            // Hollow origin
            ctx.stroke(
                Path(ellipseIn: CGRect(x: startX - 7, y: cy - 7, width: 14, height: 14)),
                with: .color(muted),
                lineWidth: 2
            )
            // Target ring
            let ringScale: CGFloat = 1.0 + 0.16 * max(0, (t - 0.7) / 0.3)
            let ringR = 11 * ringScale
            ctx.fill(
                Path(ellipseIn: CGRect(x: endX - ringR, y: cy - ringR, width: ringR * 2, height: ringR * 2)),
                with: .color(solid.opacity(0.18))
            )
            ctx.stroke(
                Path(ellipseIn: CGRect(x: endX - 9, y: cy - 9, width: 18, height: 18)),
                with: .color(solid),
                lineWidth: 2
            )
            // Moving orb snapping to target
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: curX, y: cy), radius: 6, color: solid)

        case .grabDraw:
            // TAKE: pool of dots on right -> curved pull arc into hand/circle on left
            let poolRect = CGRect(x: w * 0.56, y: h * 0.22, width: w * 0.30, height: h * 0.58)
            ctx.fill(Path(roundedRect: poolRect, cornerRadius: 8), with: .color(solid.opacity(0.10)))
            ctx.stroke(Path(roundedRect: poolRect, cornerRadius: 8), with: .color(soft), lineWidth: 1.5)

            // Existing items in pool
            for pt in [CGPoint(x: w * 0.67, y: h * 0.38), CGPoint(x: w * 0.77, y: h * 0.44), CGPoint(x: w * 0.73, y: h * 0.64)] {
                ctx.fill(Path(ellipseIn: CGRect(x: pt.x - 4, y: pt.y - 4, width: 8, height: 8)), with: .color(soft))
            }

            // Curved pull trajectory
            let from = CGPoint(x: w * 0.64, y: cy)
            let to = CGPoint(x: w * 0.24, y: cy)
            let ctrl = CGPoint(x: w * 0.44, y: h * 0.16)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: from, to: to, control: ctrl, color: solid, lineWidth: 2.2)

            // Drawn dot traveling along Bezier
            let pt = ForceCanvasPrimitives.quadPoint(p0: from, p1: ctrl, p2: to, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

            // Catch bracket on left
            var grip = Path()
            grip.addArc(center: CGPoint(x: w * 0.22, y: cy), radius: 11, startAngle: .degrees(-65), endAngle: .degrees(65), clockwise: true)
            ctx.stroke(grip, with: .color(solid), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))

        case .forgeNew:
            // MAKE: empty dashed space -> converging sparks forging a glowing diamond/star
            let center = CGPoint(x: w * 0.50, y: cy)
            let scale = 0.55 + 0.55 * t

            // Radiating forge rays
            for i in 0..<6 {
                let angle = CGFloat(i) * (.pi / 3) + 0.25
                let r1: CGFloat = 15 + 6 * (1 - t)
                let r2: CGFloat = 23 + 8 * t
                var ray = Path()
                ray.move(to: CGPoint(x: center.x + cos(angle) * r1, y: center.y + sin(angle) * r1))
                ray.addLine(to: CGPoint(x: center.x + cos(angle) * r2, y: center.y + sin(angle) * r2))
                ctx.stroke(ray, with: .color(solid.opacity(0.35 + 0.5 * t)), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
            }

            // Forged star/diamond
            let r = 13 * scale
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: center, radius: r, color: solid)

        case .holdInside:
            // HAVE: warm rounded container holding gently floating spheres inside
            let box = CGRect(x: w * 0.22, y: h * 0.20, width: w * 0.56, height: h * 0.62)
            ctx.fill(Path(roundedRect: box, cornerRadius: 12), with: .color(solid.opacity(0.12 + 0.06 * t)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 12), with: .color(solid), lineWidth: 2.2)

            let bob = (t - 0.5) * 4.5
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * 0.39, y: cy - 4 + bob), radius: 5.5, color: solid)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * 0.55, y: cy + 5 - bob), radius: 6.5, color: solid.opacity(0.85))
            ctx.fill(
                Path(ellipseIn: CGRect(x: w * 0.62 - 4, y: cy - 9 + bob * 0.6 - 4, width: 8, height: 8)),
                with: .color(soft)
            )

        case .moveAway:
            // GO: speaker dot on left -> bold arrows fanning outward to right
            let origin = CGPoint(x: w * 0.22, y: cy)
            ctx.fill(Path(ellipseIn: CGRect(x: origin.x - 6, y: origin.y - 6, width: 12, height: 12)), with: .color(muted))

            let reach = w * (0.48 + 0.30 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: origin.x + 10, y: cy), to: CGPoint(x: reach, y: cy), color: solid, lineWidth: 2.5)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: origin.x + 9, y: cy - 6), to: CGPoint(x: reach - 10, y: h * 0.24), color: solid.opacity(0.55), lineWidth: 1.8)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: origin.x + 9, y: cy + 6), to: CGPoint(x: reach - 10, y: h * 0.78), color: solid.opacity(0.55), lineWidth: 1.8)

        case .moveToward:
            // COME: speaker center beacon on right -> converging arrows arriving toward me
            let me = CGPoint(x: w * 0.74, y: cy)
            let haloR = 11 + 5 * t
            ctx.fill(Path(ellipseIn: CGRect(x: me.x - haloR, y: me.y - haloR, width: haloR * 2, height: haloR * 2)), with: .color(solid.opacity(0.18)))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: me, radius: 6.5, color: solid)

            let startOffset = (1 - t) * 14
            ForceCanvasPrimitives.drawArrow(
                in: &ctx,
                from: CGPoint(x: w * 0.16 + startOffset, y: cy),
                to: CGPoint(x: me.x - 13, y: cy),
                color: solid,
                lineWidth: 2.5
            )
            ForceCanvasPrimitives.drawArrow(
                in: &ctx,
                from: CGPoint(x: w * 0.24 + startOffset, y: h * 0.24),
                to: CGPoint(x: me.x - 11, y: cy - 8),
                color: solid.opacity(0.55),
                lineWidth: 1.8
            )
            ForceCanvasPrimitives.drawArrow(
                in: &ctx,
                from: CGPoint(x: w * 0.24 + startOffset, y: h * 0.78),
                to: CGPoint(x: me.x - 11, y: cy + 8),
                color: solid.opacity(0.55),
                lineWidth: 1.8
            )

        case .placeSet:
            // PUT: solid block descending cleanly onto a fixed horizontal anchor shelf
            var pad = Path()
            pad.move(to: CGPoint(x: w * 0.24, y: h * 0.74))
            pad.addLine(to: CGPoint(x: w * 0.76, y: h * 0.74))
            ctx.stroke(pad, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let dropY = h * (0.20 + 0.34 * t)
            let block = CGRect(x: w * 0.50 - 11, y: dropY, width: 22, height: 18)
            ctx.fill(Path(roundedRect: block, cornerRadius: 5), with: .color(solid.opacity(0.28)))
            ctx.stroke(Path(roundedRect: block, cornerRadius: 5), with: .color(solid), lineWidth: 2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.50, y: h * 0.14), to: CGPoint(x: w * 0.50, y: dropY - 3), color: soft, lineWidth: 1.8)

        case .handOver:
            // GIVE: glowing sphere releasing from left open palm along generous arc to recipient
            let a = CGPoint(x: w * 0.22, y: h * 0.62)
            let b = CGPoint(x: w * 0.78, y: h * 0.62)
            let ctrl = CGPoint(x: w * 0.50, y: h * 0.12)
            ctx.stroke(Path(ellipseIn: CGRect(x: a.x - 7, y: a.y - 7, width: 14, height: 14)), with: .color(muted), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: b.x - 7, y: b.y - 7, width: 14, height: 14)), with: .color(solid.opacity(0.22)))
            ctx.stroke(Path(ellipseIn: CGRect(x: b.x - 7, y: b.y - 7, width: 14, height: 14)), with: .color(solid), lineWidth: 2)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: a.x + 8, y: a.y - 4), to: CGPoint(x: b.x - 9, y: b.y - 4), control: ctrl, color: solid, lineWidth: 2.2)
            let pt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: a.x + 8, y: a.y - 4), p1: ctrl, p2: CGPoint(x: b.x - 9, y: b.y - 4), t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        case .sustainLoop:
            // KEEP: unwavering circular orbit maintaining steady continuous momentum
            let c = CGPoint(x: w * 0.50, y: cy)
            let r: CGFloat = min(w, h) * 0.28
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(solid.opacity(0.30)), lineWidth: 2.5)
            let angle = t * .pi * 2 - .pi / 2
            var arc = Path()
            arc.addArc(center: c, radius: r, startAngle: .radians(Double(angle - 1.2)), endAngle: .radians(Double(angle)), clockwise: false)
            ctx.stroke(arc, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            let orb = CGPoint(x: c.x + cos(angle) * r, y: c.y + sin(angle) * r)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: orb, radius: 5.5, color: solid)

        case .pivotFlip:
            // TURN: central pivot knob rotating smoothly across state markers
            let c = CGPoint(x: w * 0.50, y: cy + 2)
            let r: CGFloat = min(w, h) * 0.26
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(solid.opacity(0.14)))
            ctx.stroke(Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2)), with: .color(solid), lineWidth: 2.2)
            let angle: CGFloat = -.pi * 0.75 + t * .pi * 0.55
            var dial = Path()
            dial.move(to: c)
            dial.addLine(to: CGPoint(x: c.x + cos(angle) * (r + 5), y: c.y + sin(angle) * (r + 5)))
            ctx.stroke(dial, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: c, radius: 4, color: solid)

        case .pluckSelect:
            // PICK: lifting one glowing diamond cleanly upward out of a 3-dot row
            for i in [-1, 0, 1] {
                let x = w * 0.50 + CGFloat(i) * 20
                if i != 0 {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 5, y: h * 0.68 - 5, width: 10, height: 10)), with: .color(muted.opacity(0.6)))
                }
            }
            let liftY = h * (0.64 - 0.34 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.50, y: h * 0.70), to: CGPoint(x: w * 0.50, y: liftY + 10), color: soft, lineWidth: 1.8)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: w * 0.50, y: liftY), radius: 9 + 2 * t, color: solid)

        case .beamFocus:
            // LOOK: clean spotlight cone sweeping from eye origin onto target dot
            let eye = CGPoint(x: w * 0.20, y: cy)
            let targetY = h * (0.34 + 0.32 * t)
            let target = CGPoint(x: w * 0.76, y: targetY)
            var cone = Path()
            cone.move(to: eye)
            cone.addLine(to: CGPoint(x: target.x, y: target.y - 14))
            cone.addLine(to: CGPoint(x: target.x, y: target.y + 14))
            cone.closeSubpath()
            ctx.fill(cone, with: .color(solid.opacity(0.18)))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: eye, radius: 5, color: solid)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: target, radius: 6, color: solid)
        }
    }
}

// MARK: - Bespoke Animated Force Diagram Canvas (All 57 ForceDiagramKinds)

public struct ForceDiagramCanvasView: View {
    public let kind: ForceDiagramKind
    public let palette: DomainPalette
    public var animated: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    public init(kind: ForceDiagramKind, palette: DomainPalette, animated: Bool = false) {
        self.kind = kind
        self.palette = palette
        self.animated = animated
    }

    public var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !animated || reduceMotion)) { timeline in
            let t: CGFloat = (!animated || reduceMotion)
                ? 0.72
                : CGFloat(0.5 - 0.5 * cos(timeline.date.timeIntervalSinceReferenceDate * 2.2))
            Canvas { ctx, size in
                ForceCanvasPrimitives.drawSubtleGrid(in: &ctx, size: size, color: palette.border.opacity(0.28))
                drawDiagram(in: &ctx, size: size, t: t)
            }
        }
        .accessibilityHidden(true)
    }

    private func drawDiagram(in ctx: inout GraphicsContext, size: CGSize, t: CGFloat) {
        let w = size.width
        let h = size.height
        let cx = w * 0.5
        let cy = h * 0.5
        let solid = palette.solid
        let soft = palette.border
        let neutral = AppTheme.textMuted.opacity(0.55)
        let danger = DomainPalette.rose.solid

        switch kind {
        // MARK: Space & Vehicles
        case .stepOntoDeck:
            // Wide flat deck on right + arc stepping UP onto it
            let deck = CGRect(x: w * 0.36, y: h * 0.62, width: w * 0.52, height: h * 0.14)
            ctx.fill(Path(roundedRect: deck, cornerRadius: 4), with: .color(solid.opacity(0.22)))
            ctx.stroke(Path(roundedRect: deck, cornerRadius: 4), with: .color(solid), lineWidth: 2)
            // Bus roof rails suggesting standing room
            var rail = Path()
            rail.move(to: CGPoint(x: w * 0.40, y: h * 0.28))
            rail.addLine(to: CGPoint(x: w * 0.84, y: h * 0.28))
            ctx.stroke(rail, with: .color(soft), style: StrokeStyle(lineWidth: 2, dash: [4, 4]))

            let p0 = CGPoint(x: w * 0.16, y: h * 0.76)
            let p1 = CGPoint(x: w * 0.30, y: h * 0.32)
            let p2 = CGPoint(x: w * 0.56, y: h * 0.54)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.3)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        case .stepOffDeck:
            let deck = CGRect(x: w * 0.14, y: h * 0.56, width: w * 0.48, height: h * 0.14)
            ctx.fill(Path(roundedRect: deck, cornerRadius: 4), with: .color(solid.opacity(0.18)))
            ctx.stroke(Path(roundedRect: deck, cornerRadius: 4), with: .color(solid), lineWidth: 2)

            let p0 = CGPoint(x: w * 0.42, y: h * 0.48)
            let p1 = CGPoint(x: w * 0.68, y: h * 0.30)
            let p2 = CGPoint(x: w * 0.82, y: h * 0.78)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.3)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        case .enterBox:
            // Enclosed cabin box with small door on left
            let box = CGRect(x: w * 0.42, y: h * 0.28, width: w * 0.42, height: h * 0.46)
            ctx.fill(Path(roundedRect: box, cornerRadius: 10), with: .color(solid.opacity(0.16)))
            // Top, right, bottom walls (left open slot)
            var walls = Path()
            walls.move(to: CGPoint(x: box.minX, y: box.minY + 10))
            walls.addLine(to: CGPoint(x: box.minX, y: box.minY))
            walls.addLine(to: CGPoint(x: box.maxX, y: box.minY))
            walls.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
            walls.addLine(to: CGPoint(x: box.minX, y: box.maxY))
            walls.addLine(to: CGPoint(x: box.minX, y: box.maxY - 10))
            ctx.stroke(walls, with: .color(solid), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

            let p0 = CGPoint(x: w * 0.14, y: cy)
            let p2 = CGPoint(x: w * 0.63, y: cy)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: p0, to: p2, color: solid, lineWidth: 2.4)
            let cur = CGPoint(x: p0.x + (p2.x - p0.x) * t, y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: cur, radius: 5.5, color: solid)

        case .exitBox:
            let box = CGRect(x: w * 0.16, y: h * 0.28, width: w * 0.42, height: h * 0.46)
            ctx.fill(Path(roundedRect: box, cornerRadius: 10), with: .color(solid.opacity(0.14)))
            var walls = Path()
            walls.move(to: CGPoint(x: box.maxX, y: box.minY + 10))
            walls.addLine(to: CGPoint(x: box.maxX, y: box.minY))
            walls.addLine(to: CGPoint(x: box.minX, y: box.minY))
            walls.addLine(to: CGPoint(x: box.minX, y: box.maxY))
            walls.addLine(to: CGPoint(x: box.maxX, y: box.maxY))
            walls.addLine(to: CGPoint(x: box.maxX, y: box.maxY - 10))
            ctx.stroke(walls, with: .color(solid), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

            let p0 = CGPoint(x: w * 0.36, y: cy)
            let p2 = CGPoint(x: w * 0.85, y: cy)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: p0, to: p2, color: solid, lineWidth: 2.4)
            let cur = CGPoint(x: p0.x + (p2.x - p0.x) * t, y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: cur, radius: 5.5, color: solid)

        case .pinDestination:
            // Path with "TO" bridge arriving at a map pin
            let start = CGPoint(x: w * 0.16, y: h * 0.68)
            let end = CGPoint(x: w * 0.74, y: h * 0.66)
            let ctrl = CGPoint(x: w * 0.45, y: h * 0.40)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: start, to: CGPoint(x: end.x - 10, y: end.y), control: ctrl, color: solid, lineWidth: 2.2)

            // Map pin icon
            let pinHead = CGPoint(x: end.x, y: h * 0.38)
            var pin = Path()
            pin.addArc(center: pinHead, radius: 10, startAngle: .degrees(150), endAngle: .degrees(30), clockwise: false)
            pin.addLine(to: CGPoint(x: end.x, y: end.y))
            pin.closeSubpath()
            ctx.fill(pin, with: .color(solid.opacity(0.22)))
            ctx.stroke(pin, with: .color(solid), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: pinHead.x - 3.5, y: pinHead.y - 3.5, width: 7, height: 7)), with: .color(solid))

            let pt = ForceCanvasPrimitives.quadPoint(p0: start, p1: ctrl, p2: CGPoint(x: end.x - 10, y: end.y), t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        case .directHomeBeacon:
            // Direct magnetic line straight into a warm glowing house (no 'to' stop)
            let homeCenter = CGPoint(x: w * 0.74, y: h * 0.56)
            let halo = 18 + 6 * t
            ctx.fill(Path(ellipseIn: CGRect(x: homeCenter.x - halo, y: homeCenter.y - halo, width: halo * 2, height: halo * 2)), with: .color(solid.opacity(0.14)))
            ForceCanvasPrimitives.drawHouse(in: &ctx, center: homeCenter, scale: 1.0, color: solid)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.14, y: homeCenter.y + 2), to: CGPoint(x: homeCenter.x - 20, y: homeCenter.y + 2), color: solid, lineWidth: 2.6)
            let cur = CGPoint(x: w * 0.14 + (homeCenter.x - 22 - w * 0.14) * t, y: homeCenter.y + 2)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: cur, radius: 5, color: solid)

        // MARK: Time Physics
        case .openSlot:
            // Calendar grid with wide glowing empty middle cells
            let cols = 4
            let rows = 2
            let cellW = w * 0.15
            let cellH = h * 0.24
            let startX = cx - (CGFloat(cols) * (cellW + 5) - 5) / 2
            let startY = cy - (CGFloat(rows) * (cellH + 5) - 5) / 2
            for r in 0..<rows {
                for c in 0..<cols {
                    let rect = CGRect(x: startX + CGFloat(c) * (cellW + 5), y: startY + CGFloat(r) * (cellH + 5), width: cellW, height: cellH)
                    let isOpen = (c == 1 || c == 2)
                    if isOpen {
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(solid.opacity(0.14 + 0.10 * t)))
                        ctx.stroke(Path(roundedRect: rect, cornerRadius: 5), with: .color(solid), style: StrokeStyle(lineWidth: 1.8, dash: [3, 2]))
                    } else {
                        ctx.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(neutral.opacity(0.28)))
                    }
                }
            }

        case .flowingHourglass:
            // Hourglass draining sand smoothly
            let topY = h * 0.18
            let botY = h * 0.82
            let halfW = min(w * 0.17, 26.0)
            var frame = Path()
            frame.move(to: CGPoint(x: cx - halfW, y: topY))
            frame.addLine(to: CGPoint(x: cx + halfW, y: topY))
            frame.addLine(to: CGPoint(x: cx + 3, y: cy))
            frame.addLine(to: CGPoint(x: cx + halfW, y: botY))
            frame.addLine(to: CGPoint(x: cx - halfW, y: botY))
            frame.addLine(to: CGPoint(x: cx - 3, y: cy))
            frame.closeSubpath()
            ctx.fill(frame, with: .color(solid.opacity(0.10)))
            ctx.stroke(frame, with: .color(solid), style: StrokeStyle(lineWidth: 2, lineJoin: .round))

            // Top sand shrinking
            let topFrac = max(0.15, 1.0 - t * 0.72)
            var topSand = Path()
            topSand.move(to: CGPoint(x: cx - halfW * topFrac * 0.78, y: cy - (cy - topY) * topFrac * 0.78))
            topSand.addLine(to: CGPoint(x: cx + halfW * topFrac * 0.78, y: cy - (cy - topY) * topFrac * 0.78))
            topSand.addLine(to: CGPoint(x: cx, y: cy - 2))
            topSand.closeSubpath()
            ctx.fill(topSand, with: .color(solid.opacity(0.55)))

            // Bottom sand mound growing
            let botFrac = 0.25 + t * 0.65
            var botSand = Path()
            botSand.move(to: CGPoint(x: cx - halfW * 0.85, y: botY - 2))
            botSand.addLine(to: CGPoint(x: cx + halfW * 0.85, y: botY - 2))
            botSand.addLine(to: CGPoint(x: cx, y: botY - (botY - cy) * botFrac * 0.75))
            botSand.closeSubpath()
            ctx.fill(botSand, with: .color(solid))

            // Stream
            var stream = Path()
            stream.move(to: CGPoint(x: cx, y: cy))
            stream.addLine(to: CGPoint(x: cx, y: botY - 8))
            ctx.stroke(stream, with: .color(solid), style: StrokeStyle(lineWidth: 1.6, dash: [2, 2]))

        case .carvePackedSlot:
            // Packed blocks pushed apart horizontally to forge a bright center gap
            let spread = 6 + 11 * t
            let blockW = w * 0.16
            let blockH = h * 0.50
            let y0 = cy - blockH / 2
            let leftRect = CGRect(x: cx - spread - blockW, y: y0, width: blockW, height: blockH)
            let rightRect = CGRect(x: cx + spread, y: y0, width: blockW, height: blockH)
            ctx.fill(Path(roundedRect: leftRect, cornerRadius: 6), with: .color(neutral.opacity(0.35)))
            ctx.fill(Path(roundedRect: rightRect, cornerRadius: 6), with: .color(neutral.opacity(0.35)))

            // Carved glowing center slot
            let gapRect = CGRect(x: cx - spread + 2, y: y0 + 2, width: max(6, spread * 2 - 4), height: blockH - 4)
            ctx.fill(Path(roundedRect: gapRect, cornerRadius: 6), with: .color(solid.opacity(0.24)))
            ctx.stroke(Path(roundedRect: gapRect, cornerRadius: 6), with: .color(solid), lineWidth: 2)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: cy), radius: 5 + 3 * t, color: solid)

            // Outward push arrows
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: cx - 3, y: h * 0.16), to: CGPoint(x: cx - spread - 6, y: h * 0.16), color: solid, lineWidth: 1.8)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: cx + 3, y: h * 0.16), to: CGPoint(x: cx + spread + 6, y: h * 0.16), color: solid, lineWidth: 1.8)

        case .calmSlowWave:
            ForceCanvasPrimitives.drawSineWave(in: &ctx, rect: CGRect(x: w * 0.12, y: h * 0.30, width: w * 0.76, height: h * 0.40), cycles: 1.5, phase: t * .pi, color: solid, lineWidth: 2.5)
            let dotX = w * (0.20 + 0.60 * t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: dotX, y: cy + sin((dotX / w) * 3 * .pi + t * .pi) * h * 0.15), radius: 5, color: solid)

        // MARK: Obstacles & Momentum
        case .suddenSpike:
            // Smooth horizontal track interrupted by a sudden upward pop-up spike
            var track = Path()
            track.move(to: CGPoint(x: w * 0.12, y: h * 0.68))
            track.addLine(to: CGPoint(x: w * 0.88, y: h * 0.68))
            ctx.stroke(track, with: .color(neutral), lineWidth: 2)

            let spikeH = h * (0.24 + 0.24 * t)
            var spike = Path()
            spike.move(to: CGPoint(x: cx - 12, y: h * 0.68))
            spike.addLine(to: CGPoint(x: cx, y: h * 0.68 - spikeH))
            spike.addLine(to: CGPoint(x: cx + 12, y: h * 0.68))
            ctx.fill(spike, with: .color(solid.opacity(0.25)))
            ctx.stroke(spike, with: .color(solid), style: StrokeStyle(lineWidth: 2.4, lineJoin: .round))
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: h * 0.68 - spikeH - 6), radius: 5 + 2 * t, color: solid)

        case .jammedGears:
            // Blocked row of 3 squares stalled behind red stop bar
            let jitter = (t - 0.5) * 3
            for i in 0..<3 {
                let bx = w * 0.14 + CGFloat(i) * (w * 0.19) + (i == 2 ? jitter : 0)
                let rect = CGRect(x: bx, y: cy - 11, width: w * 0.15, height: 22)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 5), with: .color(solid.opacity(0.22 + Double(i) * 0.12)))
                ctx.stroke(Path(roundedRect: rect, cornerRadius: 5), with: .color(solid), lineWidth: 1.8)
            }
            // Hard wall barrier
            var wall = Path()
            wall.move(to: CGPoint(x: w * 0.78, y: h * 0.22))
            wall.addLine(to: CGPoint(x: w * 0.78, y: h * 0.78))
            ctx.stroke(wall, with: .color(danger), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

        case .darkTunnelWalk:
            // Shaded tunnel arch with traveler dot inside the middle
            let tunnel = CGRect(x: w * 0.24, y: h * 0.22, width: w * 0.52, height: h * 0.56)
            ctx.fill(Path(roundedRect: tunnel, cornerRadius: 16), with: .color(neutral.opacity(0.28)))
            ctx.stroke(Path(roundedRect: tunnel, cornerRadius: 16), with: .color(neutral), lineWidth: 2)
            let dotX = w * (0.34 + 0.30 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.28, y: cy), to: CGPoint(x: w * 0.70, y: cy), color: solid.opacity(0.65), lineWidth: 2)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: dotX, y: cy), radius: 6, color: solid)

        case .hopOverWall:
            // Vertical barrier wall in middle + graceful high parabolic arc leaping over
            let wall = CGRect(x: cx - 6, y: h * 0.42, width: 12, height: h * 0.42)
            ctx.fill(Path(roundedRect: wall, cornerRadius: 4), with: .color(neutral.opacity(0.45)))
            let p0 = CGPoint(x: w * 0.16, y: h * 0.76)
            let p1 = CGPoint(x: cx, y: h * 0.04)
            let p2 = CGPoint(x: w * 0.84, y: h * 0.76)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.5)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        case .breakIntoLight:
            // Tunnel on left -> radiant sun rays on right as dot exits into light
            let tunnel = CGRect(x: w * 0.12, y: h * 0.24, width: w * 0.42, height: h * 0.52)
            ctx.fill(Path(roundedRect: tunnel, cornerRadius: 12), with: .color(neutral.opacity(0.28)))
            let sunCenter = CGPoint(x: w * 0.78, y: cy)
            ctx.fill(Path(ellipseIn: CGRect(x: sunCenter.x - 18, y: sunCenter.y - 18, width: 36, height: 36)), with: .color(solid.opacity(0.16 + 0.1 * t)))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.24, y: cy), to: CGPoint(x: w * 0.78, y: cy), color: solid, lineWidth: 2.5)
            let curX = w * (0.30 + 0.48 * t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: curX, y: cy), radius: 5.5, color: solid)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: w * 0.84, y: h * 0.26), radius: 5 + 2 * t, color: solid)

        case .orbitBackToCorner:
            // Curved detour orbiting around 2 distractors and finally touching corner target
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 18, y: cy - 8, width: 10, height: 10)), with: .color(neutral.opacity(0.45)))
            ctx.fill(Path(ellipseIn: CGRect(x: cx + 4, y: cy + 6, width: 10, height: 10)), with: .color(neutral.opacity(0.45)))
            let cornerTarget = CGPoint(x: w * 0.78, y: h * 0.30)
            ctx.stroke(Path(ellipseIn: CGRect(x: cornerTarget.x - 8, y: cornerTarget.y - 8, width: 16, height: 16)), with: .color(solid), lineWidth: 2)

            let p0 = CGPoint(x: w * 0.18, y: h * 0.72)
            let p1 = CGPoint(x: w * 0.20, y: h * 0.12)
            let p2 = CGPoint(x: cornerTarget.x - 10, y: cornerTarget.y)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.2)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        // MARK: Look & Review Depth
        case .quickGlanceRay:
            let doc = CGRect(x: w * 0.56, y: h * 0.22, width: w * 0.28, height: h * 0.56)
            ctx.fill(Path(roundedRect: doc, cornerRadius: 6), with: .color(solid.opacity(0.10)))
            ctx.stroke(Path(roundedRect: doc, cornerRadius: 6), with: .color(soft), lineWidth: 1.8)
            // Eye dot + short dashed light ray
            let eye = CGPoint(x: w * 0.22, y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: eye, radius: 5, color: solid)
            var ray = Path()
            ray.move(to: CGPoint(x: eye.x + 8, y: cy))
            ray.addLine(to: CGPoint(x: doc.minX + 6, y: cy - 6 + 12 * t))
            ctx.stroke(ray, with: .color(solid), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))

        case .focusedLens:
            let doc = CGRect(x: w * 0.26, y: h * 0.20, width: w * 0.48, height: h * 0.60)
            ctx.fill(Path(roundedRect: doc, cornerRadius: 6), with: .color(neutral.opacity(0.14)))
            ctx.stroke(Path(roundedRect: doc, cornerRadius: 6), with: .color(neutral.opacity(0.5)), lineWidth: 1.5)
            // Magnifying glass hovering over doc
            let lensC = CGPoint(x: cx + (t - 0.5) * 14, y: cy - 4)
            ctx.fill(Path(ellipseIn: CGRect(x: lensC.x - 13, y: lensC.y - 13, width: 26, height: 26)), with: .color(solid.opacity(0.20)))
            ctx.stroke(Path(ellipseIn: CGRect(x: lensC.x - 13, y: lensC.y - 13, width: 26, height: 26)), with: .color(solid), lineWidth: 2.4)
            var handle = Path()
            handle.move(to: CGPoint(x: lensC.x + 9, y: lensC.y + 9))
            handle.addLine(to: CGPoint(x: lensC.x + 19, y: lensC.y + 19))
            ctx.stroke(handle, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        case .capturePins:
            // Incoming stream -> 3 pinned bullet bars extracted cleanly on a notepad
            let pad = CGRect(x: w * 0.30, y: h * 0.16, width: w * 0.46, height: h * 0.68)
            ctx.fill(Path(roundedRect: pad, cornerRadius: 7), with: .color(solid.opacity(0.10)))
            ctx.stroke(Path(roundedRect: pad, cornerRadius: 7), with: .color(solid), lineWidth: 2)
            for i in 0..<3 {
                let y = pad.minY + 14 + CGFloat(i) * 14
                let show = t >= CGFloat(i) * 0.25
                ctx.fill(Path(ellipseIn: CGRect(x: pad.minX + 9, y: y - 3, width: 6, height: 6)), with: .color(show ? solid : soft))
                var line = Path()
                line.move(to: CGPoint(x: pad.minX + 20, y: y))
                line.addLine(to: CGPoint(x: pad.maxX - 10, y: y))
                ctx.stroke(line, with: .color(show ? solid : soft), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }

        case .lineScanBeam:
            // Document with horizontal glowing scan beam sweeping top to bottom
            let doc = CGRect(x: w * 0.26, y: h * 0.16, width: w * 0.48, height: h * 0.68)
            ctx.fill(Path(roundedRect: doc, cornerRadius: 7), with: .color(solid.opacity(0.08)))
            ctx.stroke(Path(roundedRect: doc, cornerRadius: 7), with: .color(soft), lineWidth: 1.8)
            for i in 0..<4 {
                let ly = doc.minY + 11 + CGFloat(i) * 11
                var l = Path()
                l.move(to: CGPoint(x: doc.minX + 10, y: ly))
                l.addLine(to: CGPoint(x: doc.maxX - 10, y: ly))
                ctx.stroke(l, with: .color(neutral.opacity(0.45)), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            let beamY = doc.minY + 8 + (doc.height - 16) * t
            var beam = Path()
            beam.move(to: CGPoint(x: doc.minX - 6, y: beamY))
            beam.addLine(to: CGPoint(x: doc.maxX + 6, y: beamY))
            ctx.stroke(beam, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))

        case .stackXRay:
            // 3 stacked pages pierced top-to-bottom by a bold vertical arrow
            for i in 0..<3 {
                let shift = CGFloat(i) * 11
                let rect = CGRect(x: w * 0.22 + shift, y: h * 0.24 + shift * 0.6, width: w * 0.42, height: h * 0.40)
                ctx.fill(Path(roundedRect: rect, cornerRadius: 6), with: .color(solid.opacity(0.10 + Double(i) * 0.06)))
                ctx.stroke(Path(roundedRect: rect, cornerRadius: 6), with: .color(solid.opacity(0.75)), lineWidth: 1.6)
            }
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.20, y: h * 0.22), to: CGPoint(x: w * 0.80, y: h * 0.78), color: solid, lineWidth: 2.6)

        // MARK: Idea -> Decision Pipeline
        case .blankFog:
            // Soft cloudy dashed rings with hollow empty center
            for i in 0..<3 {
                let r = 10 + CGFloat(i) * 9 + 2 * t
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(neutral.opacity(0.45 - Double(i) * 0.1)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 4]))
            }

        case .radarRipple:
            // Expanding intuitive radar waves from quiet center dot
            for i in 0..<3 {
                let progress = (t + CGFloat(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let r = 6 + progress * 24
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(solid.opacity(Double(1.0 - progress) * 0.75)), lineWidth: 1.8)
            }
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx, y: cy), radius: 5, color: solid)

        case .risingSpark:
            // Spark rising upward from horizon line
            var floor = Path()
            floor.move(to: CGPoint(x: w * 0.18, y: h * 0.74))
            floor.addLine(to: CGPoint(x: w * 0.82, y: h * 0.74))
            ctx.stroke(floor, with: .color(neutral), lineWidth: 1.8)
            let sparkY = h * (0.64 - 0.34 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: cx, y: h * 0.72), to: CGPoint(x: cx, y: sparkY + 10), color: solid, lineWidth: 2)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: sparkY), radius: 9 + 3 * t, color: solid)

        case .uTurnFork:
            // Forward arrow curving back into a questioning U-turn
            var path = Path()
            path.move(to: CGPoint(x: w * 0.18, y: h * 0.66))
            path.addLine(to: CGPoint(x: w * 0.62, y: h * 0.66))
            path.addArc(center: CGPoint(x: w * 0.62, y: h * 0.48), radius: h * 0.18, startAngle: .degrees(90), endAngle: .degrees(-90), clockwise: true)
            path.addLine(to: CGPoint(x: w * 0.32, y: h * 0.30))
            ctx.stroke(path, with: .color(solid), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            ForceCanvasPrimitives.drawArrowHead(in: &ctx, tip: CGPoint(x: w * 0.32, y: h * 0.30), angle: .pi, color: solid, size: 7)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * (0.58 - 0.24 * t), y: h * 0.30), radius: 4.5, color: solid)

        case .convergingLock:
            // Two drifting branches snapping together into one solid locked circle
            let topStart = CGPoint(x: w * 0.18, y: h * 0.24)
            let botStart = CGPoint(x: w * 0.18, y: h * 0.76)
            let lock = CGPoint(x: w * 0.72, y: cy)
            var p = Path()
            p.move(to: topStart)
            p.addLine(to: lock)
            p.move(to: botStart)
            p.addLine(to: lock)
            ctx.stroke(p, with: .color(soft), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.22, y: cy), to: CGPoint(x: lock.x - 10, y: cy), color: solid, lineWidth: 2.4)
            let r = 9 + 3 * t
            ctx.fill(Path(ellipseIn: CGRect(x: lock.x - r, y: lock.y - r, width: r * 2, height: r * 2)), with: .color(solid.opacity(0.22)))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: lock, radius: 6, color: solid)

        case .launchArrow:
            // Bold rocket-forward green launch trajectory with speed bars
            for i in 0..<2 {
                var dash = Path()
                let y = cy + (i == 0 ? -12 : 12)
                dash.move(to: CGPoint(x: w * 0.16, y: y))
                dash.addLine(to: CGPoint(x: w * (0.34 + 0.12 * t), y: y))
                ctx.stroke(dash, with: .color(soft), style: StrokeStyle(lineWidth: 2, lineCap: .round))
            }
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.18, y: cy), to: CGPoint(x: w * (0.64 + 0.22 * t), y: cy), color: solid, lineWidth: 3)

        // MARK: Perspective Vectors
        case .arrowIntoHome:
            let home = CGPoint(x: w * 0.72, y: cy + 2)
            ForceCanvasPrimitives.drawHouse(in: &ctx, center: home, scale: 1.0, color: solid)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.14, y: cy + 2), to: CGPoint(x: home.x - 20, y: cy + 2), color: solid, lineWidth: 2.5)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * 0.14 + (home.x - 24 - w * 0.14) * t, y: cy + 2), radius: 5, color: solid)

        case .homeWelcomeRing:
            let home = CGPoint(x: cx, y: cy + 2)
            let ringR = 22 + 7 * t
            ctx.fill(Path(ellipseIn: CGRect(x: home.x - ringR, y: home.y - ringR, width: ringR * 2, height: ringR * 2)), with: .color(solid.opacity(0.14)))
            ctx.stroke(Path(ellipseIn: CGRect(x: home.x - ringR, y: home.y - ringR, width: ringR * 2, height: ringR * 2)), with: .color(solid.opacity(0.55)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 3]))
            ForceCanvasPrimitives.drawHouse(in: &ctx, center: home, scale: 1.05, color: solid)

        case .doubleExitHome:
            let home = CGPoint(x: w * 0.26, y: cy + 2)
            ForceCanvasPrimitives.drawHouse(in: &ctx, center: home, scale: 0.92, color: neutral)
            let tipX = w * (0.64 + 0.20 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: home.x + 18, y: cy - 6), to: CGPoint(x: tipX, y: cy - 12), color: solid, lineWidth: 2.2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: home.x + 18, y: cy + 8), to: CGPoint(x: tipX, y: cy + 14), color: solid, lineWidth: 2.2)

        case .leadingArcOut:
            let home = CGPoint(x: w * 0.22, y: h * 0.62)
            ForceCanvasPrimitives.drawHouse(in: &ctx, center: home, scale: 0.85, color: neutral)
            let p0 = CGPoint(x: w * 0.36, y: h * 0.64)
            let p1 = CGPoint(x: w * 0.58, y: h * 0.14)
            let p2 = CGPoint(x: w * 0.82, y: h * 0.54)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.4)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: w * 0.84, y: h * 0.30), radius: 5, color: solid)

        case .pingPongWave:
            // Outgoing message bubble + curved return boomerang reply
            let left = CGPoint(x: w * 0.22, y: cy)
            let right = CGPoint(x: w * 0.78, y: cy)
            ctx.fill(Path(ellipseIn: CGRect(x: left.x - 6, y: left.y - 6, width: 12, height: 12)), with: .color(neutral.opacity(0.6)))
            ctx.fill(Path(ellipseIn: CGRect(x: right.x - 6, y: right.y - 6, width: 12, height: 12)), with: .color(solid))
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: left.x + 8, y: cy - 6), to: CGPoint(x: right.x - 8, y: cy - 6), control: CGPoint(x: cx, y: h * 0.16), color: soft, lineWidth: 1.8)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: right.x - 8, y: cy + 6), to: CGPoint(x: left.x + 8, y: cy + 6), control: CGPoint(x: cx, y: h * 0.84), color: solid, lineWidth: 2.4)
            let pt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: right.x - 8, y: cy + 6), p1: CGPoint(x: cx, y: h * 0.84), p2: CGPoint(x: left.x + 8, y: cy + 6), t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 4.8, color: solid)

        // MARK: Agency & Effort
        case .delegatedGear:
            // User dot hands off -> external turning gear completes task
            let me = CGPoint(x: w * 0.20, y: cy)
            let pro = CGPoint(x: w * 0.72, y: cy)
            ctx.fill(Path(ellipseIn: CGRect(x: me.x - 6, y: me.y - 6, width: 12, height: 12)), with: .color(neutral))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: me.x + 10, y: cy), to: CGPoint(x: pro.x - 20, y: cy), color: soft, lineWidth: 2)
            // Rotating stylized gear ring
            let gearR: CGFloat = 14
            ctx.fill(Path(ellipseIn: CGRect(x: pro.x - gearR, y: pro.y - gearR, width: gearR * 2, height: gearR * 2)), with: .color(solid.opacity(0.18)))
            ctx.stroke(Path(ellipseIn: CGRect(x: pro.x - gearR, y: pro.y - gearR, width: gearR * 2, height: gearR * 2)), with: .color(solid), style: StrokeStyle(lineWidth: 3.5, dash: [5, 4], dashPhase: t * 18))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pro, radius: 5, color: solid)

        case .finishTapeCross:
            // Vertical finish line crossed cleanly by vector orb
            var tape = Path()
            tape.move(to: CGPoint(x: w * 0.70, y: h * 0.16))
            tape.addLine(to: CGPoint(x: w * 0.70, y: h * 0.84))
            ctx.stroke(tape, with: .color(solid.opacity(0.45)), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.16, y: cy), to: CGPoint(x: w * 0.84, y: cy), color: solid, lineWidth: 2.6)
            let cur = CGPoint(x: w * (0.24 + 0.56 * t), y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: cur, radius: 5.5, color: solid)

        case .uphillPush:
            // Sloped incline ramp + orb pushing steadily uphill
            var ramp = Path()
            ramp.move(to: CGPoint(x: w * 0.14, y: h * 0.78))
            ramp.addLine(to: CGPoint(x: w * 0.86, y: h * 0.30))
            ctx.stroke(ramp, with: .color(neutral), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            let x = w * (0.26 + 0.44 * t)
            let y = h * (0.70 - 0.30 * t) - 9
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: x, y: y), radius: 6.5, color: solid)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: x - 20, y: y + 14), to: CGPoint(x: x - 8, y: y + 6), color: solid, lineWidth: 2.2)

        case .generousDetour:
            // Straight shortcut (faint) vs sweeping generous extra arc
            var direct = Path()
            direct.move(to: CGPoint(x: w * 0.16, y: h * 0.68))
            direct.addLine(to: CGPoint(x: w * 0.84, y: h * 0.68))
            ctx.stroke(direct, with: .color(neutral.opacity(0.45)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
            let p0 = CGPoint(x: w * 0.16, y: h * 0.68)
            let p1 = CGPoint(x: cx, y: h * 0.02)
            let p2 = CGPoint(x: w * 0.84, y: h * 0.68)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.5)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        // MARK: Opportunity & Risk
        case .openWindow:
            let frame = CGRect(x: cx - 22, y: h * 0.18, width: 44, height: h * 0.62)
            ctx.fill(Path(roundedRect: frame, cornerRadius: 8), with: .color(solid.opacity(0.14 + 0.08 * t)))
            ctx.stroke(Path(roundedRect: frame, cornerRadius: 8), with: .color(solid), lineWidth: 2.2)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: cy), radius: 7 + 2.5 * t, color: solid)

        case .gentleDip:
            // Soft short playful hop testing the water
            var water = Path()
            water.move(to: CGPoint(x: w * 0.14, y: h * 0.66))
            water.addLine(to: CGPoint(x: w * 0.86, y: h * 0.66))
            ctx.stroke(water, with: .color(soft), lineWidth: 2)
            let p0 = CGPoint(x: w * 0.24, y: h * 0.62)
            let p1 = CGPoint(x: cx, y: h * 0.26)
            let p2 = CGPoint(x: w * 0.68, y: h * 0.62)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.2)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        case .leapGap:
            // Two cliff ledges separated by a bold gap + energetic leap arc
            let leftCliff = CGRect(x: w * 0.10, y: h * 0.64, width: w * 0.24, height: h * 0.22)
            let rightCliff = CGRect(x: w * 0.66, y: h * 0.56, width: w * 0.24, height: h * 0.30)
            ctx.fill(Path(roundedRect: leftCliff, cornerRadius: 4), with: .color(neutral.opacity(0.35)))
            ctx.fill(Path(roundedRect: rightCliff, cornerRadius: 4), with: .color(solid.opacity(0.24)))
            let p0 = CGPoint(x: w * 0.26, y: h * 0.60)
            let p1 = CGPoint(x: cx, y: h * 0.08)
            let p2 = CGPoint(x: w * 0.74, y: h * 0.52)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.5)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        case .rocketTarget:
            // Bullseye target on top-right + unstoppable diagonal rocket trajectory
            let target = CGPoint(x: w * 0.78, y: h * 0.28)
            ctx.stroke(Path(ellipseIn: CGRect(x: target.x - 13, y: target.y - 13, width: 26, height: 26)), with: .color(soft), lineWidth: 1.8)
            ctx.fill(Path(ellipseIn: CGRect(x: target.x - 5, y: target.y - 5, width: 10, height: 10)), with: .color(solid))
            let start = CGPoint(x: w * 0.16, y: h * 0.78)
            let end = CGPoint(x: target.x - 12, y: target.y + 10)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: start, to: end, color: solid, lineWidth: 2.8)
            let cur = CGPoint(x: start.x + (end.x - start.x) * t, y: start.y + (end.y - start.y) * t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: cur, radius: 5.5, color: solid)

        // MARK: Health & Energy Wave
        case .dippingWave:
            var path = Path()
            path.move(to: CGPoint(x: w * 0.14, y: h * 0.34))
            path.addQuadCurve(to: CGPoint(x: w * 0.82, y: h * 0.72), control: CGPoint(x: w * 0.56, y: h * 0.30))
            ctx.stroke(path, with: .color(solid), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ForceCanvasPrimitives.drawArrowHead(in: &ctx, tip: CGPoint(x: w * 0.82, y: h * 0.72), angle: 0.65, color: solid, size: 7)
            let pt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: w * 0.14, y: h * 0.34), p1: CGPoint(x: w * 0.56, y: h * 0.30), p2: CGPoint(x: w * 0.82, y: h * 0.72), t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        case .heavyJaggedLoad:
            var zig = Path()
            let pts: [CGPoint] = [
                CGPoint(x: w * 0.14, y: cy),
                CGPoint(x: w * 0.28, y: h * 0.26),
                CGPoint(x: w * 0.42, y: h * 0.76),
                CGPoint(x: w * 0.58, y: h * 0.24),
                CGPoint(x: w * 0.72, y: h * 0.74),
                CGPoint(x: w * 0.86, y: cy + 6)
            ]
            zig.move(to: pts[0])
            for p in pts.dropFirst() { zig.addLine(to: p) }
            ctx.stroke(zig, with: .color(solid), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))

        case .pauseBars:
            let barW: CGFloat = 10
            let barH: CGFloat = h * 0.46
            let pulse = 1.0 + 0.08 * t
            let r1 = CGRect(x: cx - 14, y: cy - barH * pulse / 2, width: barW, height: barH * pulse)
            let r2 = CGRect(x: cx + 4, y: cy - barH * pulse / 2, width: barW, height: barH * pulse)
            ctx.fill(Path(roundedRect: r1, cornerRadius: 4), with: .color(solid.opacity(0.24)))
            ctx.stroke(Path(roundedRect: r1, cornerRadius: 4), with: .color(solid), lineWidth: 2.2)
            ctx.fill(Path(roundedRect: r2, cornerRadius: 4), with: .color(solid.opacity(0.24)))
            ctx.stroke(Path(roundedRect: r2, cornerRadius: 4), with: .color(solid), lineWidth: 2.2)

        case .gentleFlatWave:
            ForceCanvasPrimitives.drawSineWave(in: &ctx, rect: CGRect(x: w * 0.14, y: h * 0.38, width: w * 0.72, height: h * 0.24), cycles: 1.0, phase: t * .pi, color: solid, lineWidth: 2.5)

        case .risingRecovery:
            let p0 = CGPoint(x: w * 0.16, y: h * 0.74)
            let p1 = CGPoint(x: w * 0.50, y: h * 0.68)
            let p2 = CGPoint(x: w * 0.84, y: h * 0.24)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.6)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)

        // MARK: Mistake & Repair
        case .derailedTrack:
            var ideal = Path()
            ideal.move(to: CGPoint(x: w * 0.14, y: cy))
            ideal.addLine(to: CGPoint(x: w * 0.84, y: cy))
            ctx.stroke(ideal, with: .color(neutral.opacity(0.45)), style: StrokeStyle(lineWidth: 1.6, dash: [4, 4]))
            var off = Path()
            off.move(to: CGPoint(x: w * 0.14, y: cy))
            off.addLine(to: CGPoint(x: w * 0.44, y: cy))
            off.addLine(to: CGPoint(x: w * 0.80, y: h * 0.78))
            ctx.stroke(off, with: .color(solid), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            ForceCanvasPrimitives.drawArrowHead(in: &ctx, tip: CGPoint(x: w * 0.80, y: h * 0.78), angle: 0.65, color: solid, size: 7)

        case .crackLine:
            let box = CGRect(x: cx - 26, y: h * 0.20, width: 52, height: h * 0.60)
            ctx.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(solid.opacity(0.12)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 8), with: .color(soft), lineWidth: 1.8)
            var crack = Path()
            crack.move(to: CGPoint(x: cx + 2, y: box.minY + 4))
            crack.addLine(to: CGPoint(x: cx - 6, y: cy - 3))
            crack.addLine(to: CGPoint(x: cx + 7, y: cy + 4))
            crack.addLine(to: CGPoint(x: cx - 3, y: box.maxY - 4))
            ctx.stroke(crack, with: .color(solid), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

        case .deflectShield:
            // Incoming arrow bouncing off curved shield
            var shield = Path()
            shield.addArc(center: CGPoint(x: w * 0.64, y: cy), radius: 22, startAngle: .degrees(135), endAngle: .degrees(225), clockwise: false)
            ctx.stroke(shield, with: .color(solid), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.16, y: cy - 8), to: CGPoint(x: w * 0.42, y: cy - 2), color: neutral, lineWidth: 2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.42, y: cy), to: CGPoint(x: w * 0.24, y: h * 0.78), color: solid, lineWidth: 2.2)

        case .fillMissingPiece:
            // Base bar with cutout notch + solid block dropping cleanly into place
            let base = CGRect(x: w * 0.16, y: h * 0.56, width: w * 0.68, height: h * 0.20)
            ctx.fill(Path(roundedRect: base, cornerRadius: 5), with: .color(neutral.opacity(0.24)))
            let dropY = h * (0.20 + 0.36 * t)
            let piece = CGRect(x: cx - 14, y: dropY, width: 28, height: h * 0.20)
            ctx.fill(Path(roundedRect: piece, cornerRadius: 5), with: .color(solid.opacity(0.32)))
            ctx.stroke(Path(roundedRect: piece, cornerRadius: 5), with: .color(solid), lineWidth: 2.2)

        case .bridgeToPerson:
            // Two person dots connected by a warm glowing bridge arc
            let a = CGPoint(x: w * 0.22, y: h * 0.64)
            let b = CGPoint(x: w * 0.78, y: h * 0.64)
            ctx.fill(Path(ellipseIn: CGRect(x: a.x - 7, y: a.y - 7, width: 14, height: 14)), with: .color(soft))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: b, radius: 7, color: solid)
            let ctrl = CGPoint(x: cx, y: h * 0.16)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: a.x + 8, y: a.y - 4), to: CGPoint(x: b.x - 9, y: b.y - 4), control: ctrl, color: solid, lineWidth: 2.5)
            let pt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: a.x + 8, y: a.y - 4), p1: ctrl, p2: CGPoint(x: b.x - 9, y: b.y - 4), t: t)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: pt, radius: 5, color: solid)

        // MARK: Skill & Habit Curve
        case .plantSeed:
            var soil = Path()
            soil.move(to: CGPoint(x: w * 0.20, y: h * 0.74))
            soil.addLine(to: CGPoint(x: w * 0.80, y: h * 0.74))
            ctx.stroke(soil, with: .color(neutral), lineWidth: 2)
            let stemTop = h * (0.64 - 0.34 * t)
            var stem = Path()
            stem.move(to: CGPoint(x: cx, y: h * 0.74))
            stem.addLine(to: CGPoint(x: cx, y: stemTop))
            ctx.stroke(stem, with: .color(solid), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            // Two leaves
            let leafL = CGRect(x: cx - 14, y: stemTop - 4, width: 14, height: 9)
            let leafR = CGRect(x: cx, y: stemTop - 8, width: 14, height: 9)
            ctx.fill(Path(ellipseIn: leafL), with: .color(solid.opacity(0.65)))
            ctx.fill(Path(ellipseIn: leafR), with: .color(solid))

        case .magneticPull:
            // Center vortex pulling orbiting dot inward
            let rOuter: CGFloat = 24
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - rOuter, y: cy - rOuter, width: rOuter * 2, height: rOuter * 2)), with: .color(soft), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx, y: cy), radius: 7, color: solid)
            let dist = 28 - 14 * t
            let angle = t * .pi * 1.4
            let orb = CGPoint(x: cx + cos(angle) * dist, y: cy + sin(angle) * dist)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: orb, radius: 4.5, color: solid)

        case .alignWaves:
            // Two waves synchronizing into harmony
            ForceCanvasPrimitives.drawSineWave(in: &ctx, rect: CGRect(x: w * 0.14, y: h * 0.28, width: w * 0.72, height: h * 0.44), cycles: 2, phase: 0, color: soft, lineWidth: 2)
            let offsetPhase = (1 - t) * .pi * 0.85
            ForceCanvasPrimitives.drawSineWave(in: &ctx, rect: CGRect(x: w * 0.14, y: h * 0.28, width: w * 0.72, height: h * 0.44), cycles: 2, phase: offsetPhase, color: solid, lineWidth: 2.5)

        case .clickBalance:
            // Tilted balance bar snapping cleanly to horizontal equilibrium
            let tilt = (1 - t) * 14
            var bar = Path()
            bar.move(to: CGPoint(x: w * 0.18, y: cy + tilt))
            bar.addLine(to: CGPoint(x: w * 0.82, y: cy - tilt))
            ctx.stroke(bar, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            // Fulcrum triangle
            var tri = Path()
            tri.move(to: CGPoint(x: cx, y: cy + 3))
            tri.addLine(to: CGPoint(x: cx - 10, y: h * 0.78))
            tri.addLine(to: CGPoint(x: cx + 10, y: h * 0.78))
            tri.closeSubpath()
            ctx.fill(tri, with: .color(solid.opacity(0.28)))
            ctx.stroke(tri, with: .color(solid), lineWidth: 1.8)

        case .ascendingSteps:
            let steps = 4
            let stepW = w * 0.15
            let startX = w * 0.18
            for i in 0..<steps {
                let bh = h * (0.18 + CGFloat(i) * 0.14)
                let rect = CGRect(x: startX + CGFloat(i) * (stepW + 4), y: h * 0.82 - bh, width: stepW, height: bh)
                let active = CGFloat(i) / CGFloat(steps - 1) <= t + 0.15
                ctx.fill(Path(roundedRect: rect, cornerRadius: 4), with: .color(active ? solid.opacity(0.22 + Double(i) * 0.16) : neutral.opacity(0.2)))
                ctx.stroke(Path(roundedRect: rect, cornerRadius: 4), with: .color(active ? solid : neutral.opacity(0.4)), lineWidth: 1.6)
            }

        // MARK: Back Direction Quartet
        case .reverseItemReturn:
            // Package box carried backward to shop icon on left
            let shop = CGRect(x: w * 0.14, y: h * 0.34, width: 22, height: h * 0.34)
            ctx.fill(Path(roundedRect: shop, cornerRadius: 5), with: .color(neutral.opacity(0.26)))
            ctx.stroke(Path(roundedRect: shop, cornerRadius: 5), with: .color(neutral), lineWidth: 1.8)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: w * 0.82, y: cy), to: CGPoint(x: w * 0.38, y: cy), control: CGPoint(x: w * 0.60, y: h * 0.18), color: solid, lineWidth: 2.4)
            let boxPt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: w * 0.82, y: cy), p1: CGPoint(x: w * 0.60, y: h * 0.18), p2: CGPoint(x: w * 0.38, y: cy), t: t)
            ctx.fill(Path(roundedRect: CGRect(x: boxPt.x - 5, y: boxPt.y - 5, width: 10, height: 10), cornerRadius: 2), with: .color(solid))

        case .retreatAway:
            // Speaker on right -> arrow reversing AWAY to previous spot on left
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.78 - 6, y: cy - 6, width: 12, height: 12)), with: .color(neutral))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.70, y: cy), to: CGPoint(x: w * (0.44 - 0.26 * t), y: cy), color: solid, lineWidth: 2.6)

        case .returnToCenter:
            // Distant dot curving back INTO speaker's glowing center
            let center = CGPoint(x: w * 0.72, y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: center, radius: 7, color: solid)
            let p0 = CGPoint(x: w * 0.18, y: h * 0.70)
            let p1 = CGPoint(x: w * 0.38, y: h * 0.16)
            let p2 = CGPoint(x: center.x - 12, y: cy)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.4)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5, color: solid)

        // MARK: Devices, Switches, Placement & Expansion Forces
        case .switchFlipOn:
            let pill = CGRect(x: cx - 26, y: cy - 13, width: 52, height: 26)
            ctx.fill(Path(roundedRect: pill, cornerRadius: 13), with: .color(solid.opacity(0.22 + 0.18 * t)))
            ctx.stroke(Path(roundedRect: pill, cornerRadius: 13), with: .color(solid), lineWidth: 2)
            let knobX = pill.minX + 13 + 26 * t
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: knobX, y: cy), radius: 8, color: solid)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: pill.maxX + 12, y: cy - 10), radius: 4 + 3 * t, color: solid)

        case .switchFlipOff:
            let pill = CGRect(x: cx - 26, y: cy - 13, width: 52, height: 26)
            ctx.fill(Path(roundedRect: pill, cornerRadius: 13), with: .color(neutral.opacity(0.20)))
            ctx.stroke(Path(roundedRect: pill, cornerRadius: 13), with: .color(neutral), lineWidth: 2)
            let knobX = pill.maxX - 13 - 26 * t
            ctx.fill(Path(ellipseIn: CGRect(x: knobX - 8, y: cy - 8, width: 16, height: 16)), with: .color(solid.opacity(0.85)))

        case .dialBoostUp:
            for i in 0..<4 {
                let bx = w * 0.22 + CGFloat(i) * (w * 0.14)
                let bh = h * (0.16 + CGFloat(i) * 0.13) * (0.7 + 0.3 * t)
                let r = CGRect(x: bx, y: h * 0.78 - bh, width: w * 0.09, height: bh)
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(solid.opacity(0.30 + Double(i) * 0.18)))
            }
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.20, y: h * 0.56), to: CGPoint(x: w * 0.80, y: h * 0.18), color: solid, lineWidth: 2.5)

        case .dialLowerDown:
            for i in 0..<4 {
                let bx = w * 0.22 + CGFloat(i) * (w * 0.14)
                let bh = h * (0.55 - CGFloat(i) * 0.11)
                let r = CGRect(x: bx, y: h * 0.78 - bh, width: w * 0.09, height: bh)
                ctx.fill(Path(roundedRect: r, cornerRadius: 3), with: .color(solid.opacity(0.65 - Double(i) * 0.14)))
            }
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.22, y: h * 0.20), to: CGPoint(x: w * 0.80, y: h * 0.64), color: solid, lineWidth: 2.5)

        case .placeDownPad:
            var surface = Path()
            surface.move(to: CGPoint(x: w * 0.18, y: h * 0.76))
            surface.addLine(to: CGPoint(x: w * 0.82, y: h * 0.76))
            ctx.stroke(surface, with: .color(neutral), style: StrokeStyle(lineWidth: 2.4, lineCap: .round))
            let y = h * (0.20 + 0.34 * t)
            let box = CGRect(x: cx - 14, y: y, width: 28, height: 18)
            ctx.fill(Path(roundedRect: box, cornerRadius: 5), with: .color(solid.opacity(0.26)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 5), with: .color(solid), lineWidth: 2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: cx, y: h * 0.12), to: CGPoint(x: cx, y: y - 3), color: solid, lineWidth: 2)

        case .tuckIntoDrawer:
            let drawer = CGRect(x: w * 0.56, y: h * 0.28, width: w * 0.30, height: h * 0.44)
            ctx.fill(Path(roundedRect: drawer, cornerRadius: 7), with: .color(solid.opacity(0.14)))
            ctx.stroke(Path(roundedRect: drawer, cornerRadius: 7), with: .color(solid), lineWidth: 2)
            let bx = w * (0.16 + 0.46 * t)
            ctx.fill(Path(roundedRect: CGRect(x: bx - 8, y: cy - 8, width: 16, height: 16), cornerRadius: 4), with: .color(solid))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.18, y: cy), to: CGPoint(x: drawer.minX - 6, y: cy), color: soft, lineWidth: 2)

        case .snapPiecesTogether:
            let gap = (1 - t) * 18
            let left = CGRect(x: cx - 22 - gap, y: cy - 13, width: 20, height: 26)
            let right = CGRect(x: cx + 2 + gap, y: cy - 13, width: 20, height: 26)
            ctx.fill(Path(roundedRect: left, cornerRadius: 5), with: .color(solid.opacity(0.28)))
            ctx.stroke(Path(roundedRect: left, cornerRadius: 5), with: .color(solid), lineWidth: 2)
            ctx.fill(Path(roundedRect: right, cornerRadius: 5), with: .color(solid.opacity(0.45)))
            ctx.stroke(Path(roundedRect: right, cornerRadius: 5), with: .color(solid), lineWidth: 2)
            if t > 0.72 {
                ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: cy - 18), radius: 6, color: solid)
            }

        case .drapeLayerOn:
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 9, y: cy - 3, width: 18, height: 18)), with: .color(neutral.opacity(0.4)))
            var arch = Path()
            let drop = (1 - t) * 14
            arch.addArc(center: CGPoint(x: cx, y: cy + 6 - drop), radius: 19, startAngle: .degrees(190), endAngle: .degrees(-10), clockwise: false)
            ctx.stroke(arch, with: .color(solid), style: StrokeStyle(lineWidth: 3.5, lineCap: .round))

        case .pushLaterClock:
            let startX = w * 0.24
            let pushedX = w * (0.48 + 0.28 * t)
            ctx.stroke(Path(roundedRect: CGRect(x: startX - 9, y: cy - 11, width: 18, height: 22), cornerRadius: 4), with: .color(neutral.opacity(0.5)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 2]))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: startX + 12, y: cy), to: CGPoint(x: pushedX - 13, y: cy), color: solid, lineWidth: 2.2)
            ctx.fill(Path(roundedRect: CGRect(x: pushedX - 9, y: cy - 11, width: 18, height: 22), cornerRadius: 4), with: .color(solid.opacity(0.28)))
            ctx.stroke(Path(roundedRect: CGRect(x: pushedX - 9, y: cy - 11, width: 18, height: 22), cornerRadius: 4), with: .color(solid), lineWidth: 2)

        case .endureHeavyWaves:
            // Steady pillar standing calm amidst incoming dashed stress waves
            let pillar = CGRect(x: cx - 7, y: h * 0.24, width: 14, height: h * 0.54)
            ctx.fill(Path(roundedRect: pillar, cornerRadius: 5), with: .color(solid.opacity(0.30)))
            ctx.stroke(Path(roundedRect: pillar, cornerRadius: 5), with: .color(solid), lineWidth: 2.2)
            for i in 0..<3 {
                let y = h * (0.30 + CGFloat(i) * 0.18)
                let shift = t * 10
                ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.12 + shift, y: y), to: CGPoint(x: cx - 12, y: y), color: neutral, lineWidth: 1.8)
            }

        case .liftFromCluster:
            for i in 0..<4 {
                let x = w * 0.20 + CGFloat(i) * (w * 0.20)
                if i == 2 {
                    let y = h * (0.64 - 0.36 * t)
                    ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: x, y: y), radius: 8 + 2 * t, color: solid)
                    ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: x, y: h * 0.72), to: CGPoint(x: x, y: y + 10), color: soft, lineWidth: 1.8)
                } else {
                    ctx.fill(Path(ellipseIn: CGRect(x: x - 5, y: h * 0.68 - 5, width: 10, height: 10)), with: .color(neutral.opacity(0.48)))
                }
            }

        case .swoopGrabGo:
            let p0 = CGPoint(x: w * 0.14, y: h * 0.28)
            let p1 = CGPoint(x: cx, y: h * 0.86)
            let p2 = CGPoint(x: w * 0.86, y: h * 0.28)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: p0, to: p2, control: p1, color: solid, lineWidth: 2.4)
            let pt = ForceCanvasPrimitives.quadPoint(p0: p0, p1: p1, p2: p2, t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 5.5, color: solid)
            ctx.stroke(Path(roundedRect: CGRect(x: cx - 7, y: h * 0.56, width: 14, height: 12), cornerRadius: 3), with: .color(soft), lineWidth: 1.6)

        case .carPickupArc:
            var road = Path()
            road.move(to: CGPoint(x: w * 0.12, y: h * 0.74))
            road.addLine(to: CGPoint(x: w * 0.88, y: h * 0.74))
            ctx.stroke(road, with: .color(neutral.opacity(0.5)), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
            let x = w * (0.20 + 0.58 * t)
            let car = CGRect(x: x - 16, y: h * 0.48, width: 32, height: 18)
            ctx.fill(Path(roundedRect: car, cornerRadius: 6), with: .color(solid.opacity(0.28)))
            ctx.stroke(Path(roundedRect: car, cornerRadius: 6), with: .color(solid), lineWidth: 2)
            ctx.fill(Path(ellipseIn: CGRect(x: x - 11, y: h * 0.64, width: 7, height: 7)), with: .color(solid))
            ctx.fill(Path(ellipseIn: CGRect(x: x + 4, y: h * 0.64, width: 7, height: 7)), with: .color(solid))

        case .absorbAirSparks:
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx, y: cy), radius: 8, color: solid)
            for i in 0..<5 {
                let a = CGFloat(i) * (.pi * 2 / 5) + 0.3
                let dist = 30 - 16 * t
                let pt = CGPoint(x: cx + cos(a) * dist, y: cy + sin(a) * dist)
                ForceCanvasPrimitives.drawSpark(in: &ctx, center: pt, radius: 4, color: solid.opacity(0.8))
            }

        case .releaseDropFlag:
            var track = Path()
            track.move(to: CGPoint(x: w * 0.16, y: h * 0.34))
            track.addLine(to: CGPoint(x: w * 0.50, y: h * 0.34))
            ctx.stroke(track, with: .color(neutral), lineWidth: 2)
            let dropY = h * (0.38 + 0.34 * t)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.50, y: h * 0.34), to: CGPoint(x: w * 0.50, y: dropY), color: solid, lineWidth: 2.4)
            ctx.stroke(Path(ellipseIn: CGRect(x: w * 0.50 - 7, y: dropY + 2, width: 14, height: 14)), with: .color(solid), lineWidth: 2)

        case .lendHelpingArc:
            let helper = CGPoint(x: w * 0.24, y: h * 0.56)
            let friend = CGPoint(x: w * 0.76, y: h * 0.56)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: helper, radius: 6, color: solid)
            ctx.fill(Path(ellipseIn: CGRect(x: friend.x - 6, y: friend.y - 6, width: 12, height: 12)), with: .color(soft))
            let ctrl = CGPoint(x: cx, y: h * 0.18)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: helper.x + 8, y: helper.y - 4), to: CGPoint(x: friend.x - 8, y: friend.y - 4), control: ctrl, color: solid, lineWidth: 2.4)
            let pt = ForceCanvasPrimitives.quadPoint(p0: CGPoint(x: helper.x + 8, y: helper.y - 4), p1: ctrl, p2: CGPoint(x: friend.x - 8, y: friend.y - 4), t: t)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: pt, radius: 4.5, color: solid)

        case .bendYieldWall:
            // Vertical wall bowing/yielding to steady incoming pressure
            let bend = 16 * t
            var wall = Path()
            wall.move(to: CGPoint(x: w * 0.62, y: h * 0.18))
            wall.addQuadCurve(to: CGPoint(x: w * 0.62, y: h * 0.82), control: CGPoint(x: w * 0.62 + bend, y: cy))
            ctx.stroke(wall, with: .color(solid), style: StrokeStyle(lineWidth: 3, lineCap: .round))
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.18, y: cy), to: CGPoint(x: w * 0.52 + bend * 0.5, y: cy), color: solid, lineWidth: 2.4)

        case .ringSignalWave:
            let a = CGPoint(x: w * 0.22, y: cy)
            let b = CGPoint(x: w * 0.78, y: cy)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: a, radius: 5.5, color: solid)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: b, radius: 5.5, color: solid)
            for i in 0..<3 {
                let p = (t + CGFloat(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let x = a.x + 12 + (b.x - a.x - 24) * p
                ctx.fill(Path(ellipseIn: CGRect(x: x - 3.5, y: cy - 3.5, width: 7, height: 7)), with: .color(solid.opacity(Double(1.0 - abs(p - 0.5) * 1.6))))
            }

        case .watchfulEyeArc:
            let eye = CGPoint(x: w * 0.22, y: h * 0.30)
            let target = CGPoint(x: w * 0.72, y: h * 0.66)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: eye, radius: 5.5, color: solid)
            let halo = 12 + 4 * t
            ctx.stroke(Path(ellipseIn: CGRect(x: target.x - halo, y: target.y - halo, width: halo * 2, height: halo * 2)), with: .color(solid.opacity(0.45)), style: StrokeStyle(lineWidth: 1.6, dash: [3, 3]))
            ctx.fill(Path(ellipseIn: CGRect(x: target.x - 6, y: target.y - 6, width: 12, height: 12)), with: .color(solid))
            var sight = Path()
            sight.move(to: eye)
            sight.addLine(to: target)
            ctx.stroke(sight, with: .color(solid.opacity(0.65)), style: StrokeStyle(lineWidth: 1.8, dash: [4, 3]))

        case .paceSyncRunners:
            let leadX = w * (0.34 + 0.44 * t)
            let followX = leadX - 16
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.14, y: cy - 11), to: CGPoint(x: leadX, y: cy - 11), color: soft, lineWidth: 2.2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: CGPoint(x: w * 0.14, y: cy + 11), to: CGPoint(x: followX + 14, y: cy + 11), color: solid, lineWidth: 2.6)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: leadX, y: cy - 11), radius: 4.5, color: soft)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: followX + 14, y: cy + 11), radius: 5, color: solid)

        case .lockedVaultDot:
            let box = CGRect(x: cx - 18, y: cy - 14, width: 36, height: 30)
            ctx.fill(Path(roundedRect: box, cornerRadius: 8), with: .color(solid.opacity(0.18 + 0.08 * t)))
            ctx.stroke(Path(roundedRect: box, cornerRadius: 8), with: .color(solid), lineWidth: 2.3)
            var shackle = Path()
            shackle.addArc(center: CGPoint(x: cx, y: box.minY), radius: 10, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            ctx.stroke(shackle, with: .color(solid), lineWidth: 2.3)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx, y: cy + 2), radius: 4.5, color: solid)

        case .searchRadarSweep:
            let r: CGFloat = min(w, h) * 0.34
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(soft), lineWidth: 1.6)
            let angle = t * .pi * 2
            var sweep = Path()
            sweep.move(to: CGPoint(x: cx, y: cy))
            sweep.addLine(to: CGPoint(x: cx + cos(angle) * r, y: cy + sin(angle) * r))
            ctx.stroke(sweep, with: .color(solid), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx + r * 0.55, y: cy - r * 0.35), radius: 4.5, color: solid)

        case .horizonLookAhead:
            var horizon = Path()
            horizon.move(to: CGPoint(x: w * 0.14, y: h * 0.70))
            horizon.addLine(to: CGPoint(x: w * 0.86, y: h * 0.70))
            ctx.stroke(horizon, with: .color(neutral), lineWidth: 1.8)
            let sun = CGPoint(x: w * 0.76, y: h * 0.34)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: sun, radius: 9 + 3 * t, color: solid)
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: CGPoint(x: w * 0.18, y: h * 0.66), to: CGPoint(x: sun.x - 14, y: sun.y + 8), control: CGPoint(x: w * 0.44, y: h * 0.42), color: solid, lineWidth: 2.3)

        case .twistRevealFlip:
            let p0 = CGPoint(x: w * 0.16, y: h * 0.64)
            let mid = CGPoint(x: cx, y: h * 0.64)
            let end = CGPoint(x: w * 0.80, y: h * 0.28)
            var path = Path()
            path.move(to: p0)
            path.addLine(to: mid)
            ctx.stroke(path, with: .color(neutral), style: StrokeStyle(lineWidth: 2, dash: [4, 3]))
            ForceCanvasPrimitives.drawCurvedArrow(in: &ctx, from: mid, to: end, control: CGPoint(x: w * 0.58, y: h * 0.30), color: solid, lineWidth: 2.5)
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: end, radius: 6 + 2 * t, color: solid)

        case .splitScalesTilt:
            let tilt = sin(t * .pi * 2) * 8
            var beam = Path()
            beam.move(to: CGPoint(x: w * 0.20, y: cy + tilt))
            beam.addLine(to: CGPoint(x: w * 0.80, y: cy - tilt))
            ctx.stroke(beam, with: .color(solid), style: StrokeStyle(lineWidth: 2.6, lineCap: .round))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * 0.20, y: cy + tilt), radius: 5.5, color: solid)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: w * 0.80, y: cy - tilt), radius: 5.5, color: soft)
            ctx.fill(Path(ellipseIn: CGRect(x: cx - 4, y: cy + 8, width: 8, height: 8)), with: .color(neutral))

        case .spotlightFrame:
            let frame = CGRect(x: cx - 22, y: cy - 16, width: 44, height: 32)
            ctx.fill(Path(roundedRect: frame, cornerRadius: 7), with: .color(solid.opacity(0.14 + 0.10 * t)))
            ctx.stroke(Path(roundedRect: frame, cornerRadius: 7), with: .color(solid), lineWidth: 2.2)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: CGPoint(x: cx, y: cy), radius: 6, color: solid)

        case .burstSpikeWave:
            let c = CGPoint(x: cx, y: cy)
            for i in 0..<8 {
                let a = CGFloat(i) * (.pi / 4)
                let r1: CGFloat = 9
                let r2: CGFloat = 17 + 10 * t
                var ray = Path()
                ray.move(to: CGPoint(x: c.x + cos(a) * r1, y: c.y + sin(a) * r1))
                ray.addLine(to: CGPoint(x: c.x + cos(a) * r2, y: c.y + sin(a) * r2))
                ctx.stroke(ray, with: .color(solid), style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: c, radius: 6, color: solid)

        case .magnetBondTwo:
            let gap = 22 - 11 * t
            let a = CGPoint(x: cx - gap, y: cy)
            let b = CGPoint(x: cx + gap, y: cy)
            ctx.stroke(Path(ellipseIn: CGRect(x: cx - gap - 10, y: cy - 16, width: (gap + 10) * 2, height: 32)), with: .color(soft.opacity(0.65)), style: StrokeStyle(lineWidth: 1.5, dash: [3, 3]))
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: a, radius: 6.5, color: solid)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: b, radius: 6.5, color: solid.opacity(0.8))

        case .rippleImpactRings:
            for i in 0..<3 {
                let p = (t + CGFloat(i) * 0.33).truncatingRemainder(dividingBy: 1.0)
                let r = 8 + p * 26
                ctx.stroke(Path(ellipseIn: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2)), with: .color(solid.opacity(Double(1.0 - p) * 0.85)), lineWidth: 2.2)
            }
            ForceCanvasPrimitives.drawSpark(in: &ctx, center: CGPoint(x: cx, y: cy), radius: 7, color: solid)

        case .crossroadsCompass:
            let c = CGPoint(x: cx, y: cy)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: c, to: CGPoint(x: cx, y: h * 0.16), color: solid, lineWidth: 2.2)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: c, to: CGPoint(x: w * 0.82, y: cy), color: soft, lineWidth: 1.8)
            ForceCanvasPrimitives.drawArrow(in: &ctx, from: c, to: CGPoint(x: w * 0.18, y: cy), color: soft, lineWidth: 1.8)
            ForceCanvasPrimitives.drawGlowingDot(in: &ctx, at: c, radius: 5 + 1.5 * t, color: solid)
        }
    }
}

// MARK: - Shared Vector Drawing Primitives

private enum ForceCanvasPrimitives {
    static func drawSubtleGrid(in ctx: inout GraphicsContext, size: CGSize, color: Color) {
        let step: CGFloat = 14
        var x: CGFloat = step
        while x < size.width {
            var y: CGFloat = step
            while y < size.height {
                ctx.fill(Path(ellipseIn: CGRect(x: x - 0.75, y: y - 0.75, width: 1.5, height: 1.5)), with: .color(color))
                y += step
            }
            x += step
        }
    }

    static func drawGlowingDot(in ctx: inout GraphicsContext, at pt: CGPoint, radius: CGFloat, color: Color) {
        let glowR = radius * 1.9
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - glowR, y: pt.y - glowR, width: glowR * 2, height: glowR * 2)), with: .color(color.opacity(0.20)))
        ctx.fill(Path(ellipseIn: CGRect(x: pt.x - radius, y: pt.y - radius, width: radius * 2, height: radius * 2)), with: .color(color))
    }

    static func drawArrow(in ctx: inout GraphicsContext, from: CGPoint, to: CGPoint, color: Color, lineWidth: CGFloat) {
        var line = Path()
        line.move(to: from)
        line.addLine(to: to)
        ctx.stroke(line, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        let angle = atan2(to.y - from.y, to.x - from.x)
        drawArrowHead(in: &ctx, tip: to, angle: angle, color: color, size: 6.5 + lineWidth * 0.5)
    }

    static func drawCurvedArrow(in ctx: inout GraphicsContext, from: CGPoint, to: CGPoint, control: CGPoint, color: Color, lineWidth: CGFloat) {
        var curve = Path()
        curve.move(to: from)
        curve.addQuadCurve(to: to, control: control)
        ctx.stroke(curve, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
        let angle = atan2(to.y - control.y, to.x - control.x)
        drawArrowHead(in: &ctx, tip: to, angle: angle, color: color, size: 6.5 + lineWidth * 0.5)
    }

    static func drawArrowHead(in ctx: inout GraphicsContext, tip: CGPoint, angle: CGFloat, color: Color, size: CGFloat) {
        let spread: CGFloat = 0.52
        var head = Path()
        head.move(to: CGPoint(x: tip.x - cos(angle - spread) * size, y: tip.y - sin(angle - spread) * size))
        head.addLine(to: tip)
        head.addLine(to: CGPoint(x: tip.x - cos(angle + spread) * size, y: tip.y - sin(angle + spread) * size))
        ctx.stroke(head, with: .color(color), style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round))
    }

    static func quadPoint(p0: CGPoint, p1: CGPoint, p2: CGPoint, t: CGFloat) -> CGPoint {
        let inv = 1 - t
        let x = inv * inv * p0.x + 2 * inv * t * p1.x + t * t * p2.x
        let y = inv * inv * p0.y + 2 * inv * t * p1.y + t * t * p2.y
        return CGPoint(x: x, y: y)
    }

    static func drawSpark(in ctx: inout GraphicsContext, center: CGPoint, radius: CGFloat, color: Color) {
        let inner = radius * 0.36
        var star = Path()
        for i in 0..<8 {
            let r = (i % 2 == 0) ? radius : inner
            let a = CGFloat(i) * (.pi / 4) - (.pi / 2)
            let pt = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
            if i == 0 { star.move(to: pt) } else { star.addLine(to: pt) }
        }
        star.closeSubpath()
        ctx.fill(star, with: .color(color))
    }

    static func drawHouse(in ctx: inout GraphicsContext, center: CGPoint, scale: CGFloat, color: Color) {
        let s = 14 * scale
        var roof = Path()
        roof.move(to: CGPoint(x: center.x - s, y: center.y - 2))
        roof.addLine(to: CGPoint(x: center.x, y: center.y - s))
        roof.addLine(to: CGPoint(x: center.x + s, y: center.y - 2))
        let body = Path(roundedRect: CGRect(x: center.x - s * 0.72, y: center.y - 2, width: s * 1.44, height: s * 0.96), cornerRadius: 3)
        ctx.fill(body, with: .color(color.opacity(0.18)))
        ctx.stroke(body, with: .color(color), lineWidth: 2)
        ctx.stroke(roof, with: .color(color), style: StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round))
    }

    static func drawSineWave(in ctx: inout GraphicsContext, rect: CGRect, cycles: CGFloat, phase: CGFloat, color: Color, lineWidth: CGFloat) {
        var path = Path()
        let steps = 40
        for i in 0...steps {
            let frac = CGFloat(i) / CGFloat(steps)
            let x = rect.minX + frac * rect.width
            let y = rect.midY + sin(frac * cycles * 2 * .pi + phase) * (rect.height * 0.44)
            if i == 0 { path.move(to: CGPoint(x: x, y: y)) } else { path.addLine(to: CGPoint(x: x, y: y)) }
        }
        ctx.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
    }
}
