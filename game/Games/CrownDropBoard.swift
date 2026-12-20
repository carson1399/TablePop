import Combine
import RealityKit
import SwiftUI

struct CrownDropBoard: UIViewRepresentable {
    enum Status: Equatable {
        case ready, settling, pulled, fallen
    }

    let roundID: UUID
    let interactive: Bool
    let onUpdate: (Status, UUID) -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> ARView {
        let view = ARView(frame: .zero, cameraMode: .nonAR, automaticallyConfigureSession: false)
        view.environment.background = .color(UIColor(red: 0.075, green: 0.065, blue: 0.118, alpha: 1))
        context.coordinator.install(in: view)
        return view
    }

    func updateUIView(_ view: ARView, context: Context) {
        context.coordinator.report = { status in onUpdate(status, roundID) }
        context.coordinator.setInteractive(interactive)
    }

    static func dismantleUIView(_ uiView: ARView, coordinator: Coordinator) {
        coordinator.stop()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        private enum PanMode {
            case plank, camera
        }

        private struct Plank {
            let entity: ModelEntity
            let axis: SIMD3<Float>
        }

        private struct Pull {
            enum Phase { case dragging, extracting, returning }
            let plank: Plank
            let directionOnScreen: SIMD2<Float>
            let pointsPerMeter: Float
            var origin: SIMD3<Float>
            var target: Float = 0
            var phase = Phase.dragging
        }

        private struct Settling {
            let didRemove: Bool
            var elapsed: Float = 0
            var quiet: Float = 0
        }

        private let length: Float = 0.245
        private let width: Float = 0.078
        private let height: Float = 0.037
        private let stageHeight: Float = 0.032
        private let levels = 7
        private weak var view: ARView?
        private weak var camera: PerspectiveCamera?
        private let cameraFocus: SIMD3<Float> = [0, 0.15, 0]
        private let defaultCameraOffset: SIMD3<Float> = [0.56, 0.40, 0.88]
        private let cameraDistanceLimits: ClosedRange<Float> = 0.72...1.50
        private var cameraAngle: Float = 0
        private var cameraDistance: Float = 1
        private var isZooming = false
        private var panMode: PanMode?
        private var events: Cancellable?
        private var planks: [ObjectIdentifier: Plank] = [:]
        private var crown: ModelEntity?
        private var crownStart: SIMD3<Float> = .zero
        private var pull: Pull?
        private var settling: Settling?
        private var isInteractive = true
        private var didFall = false
        private var warmup: Float = 0.25
        var report: ((Status) -> Void)?

        private var clearance: Float { length + 0.012 }

        func install(in view: ARView) {
            self.view = view
            let root = AnchorEntity(world: .zero)
            let camera = PerspectiveCamera()
            camera.camera.fieldOfViewInDegrees = 36
            root.addChild(camera)
            self.camera = camera
            updateCamera()

            let light = DirectionalLight()
            light.light.intensity = 2_800
            light.light.color = UIColor(red: 1, green: 0.87, blue: 0.70, alpha: 1)
            light.look(at: .zero, from: [0.2, 0.75, 0.4], relativeTo: nil)
            root.addChild(light)
            let fill = DirectionalLight()
            fill.light.intensity = 1_650
            fill.light.color = UIColor(red: 0.70, green: 0.64, blue: 1, alpha: 1)
            fill.look(at: .zero, from: [-0.5, 0.45, -0.45], relativeTo: nil)
            root.addChild(fill)

            let stageSize = SIMD3<Float>(0.38, stageHeight, 0.38)
            let stage = ModelEntity(mesh: .generateBox(size: stageSize, cornerRadius: 0.012),
                                    materials: [SimpleMaterial(color: UIColor(white: 0.16, alpha: 1), isMetallic: false)])
            stage.position.y = stageHeight / 2
            let stageShape = ShapeResource.generateBox(size: stageSize)
            stage.collision = CollisionComponent(shapes: [stageShape])
            stage.physicsBody = PhysicsBodyComponent(mode: .static)
            root.addChild(stage)

            let floor = ModelEntity()
            floor.position.y = -0.015
            floor.collision = CollisionComponent(shapes: [.generateBox(size: [1.8, 0.03, 1.8])])
            floor.physicsBody = PhysicsBodyComponent(mode: .static)
            root.addChild(floor)

            buildTower(in: root)
            view.scene.addAnchor(root)
            events = view.scene.subscribe(to: SceneEvents.Update.self) { [weak self] event in
                self?.step(Float(min(event.deltaTime, 1.0 / 20)))
            }

            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)

            let pinch = UIPinchGestureRecognizer(target: self, action: #selector(handlePinch(_:)))
            pinch.delegate = self
            view.addGestureRecognizer(pinch)
        }

        func setInteractive(_ enabled: Bool) {
            isInteractive = enabled
            if !enabled {
                panMode = nil
                isZooming = false
                finishDrag(cancel: true)
            }
        }

        func stop() {
            events?.cancel()
            events = nil
            report = nil
        }

        private func buildTower(in root: Entity) {
            let wood = [UIColor(red: 0.73, green: 0.38, blue: 0.20, alpha: 1),
                        UIColor(red: 0.86, green: 0.51, blue: 0.29, alpha: 1),
                        UIColor(red: 0.65, green: 0.29, blue: 0.15, alpha: 1)]
            let material = PhysicsMaterialResource.generate(friction: 0.58, restitution: 0.02)
            let size = SIMD3<Float>(length, height, width)
            let plankMesh = MeshResource.generateBox(size: size, cornerRadius: 0.004)
            let shape = ShapeResource.generateBox(size: size)
            for row in 0..<levels {
                let acrossX = row.isMultiple(of: 2)
                let axis: SIMD3<Float> = acrossX ? [1, 0, 0] : [0, 0, 1]
                for column in -1...1 {
                    let color = wood[(row + column + 1) % wood.count]
                    let block = ModelEntity(mesh: plankMesh, materials: [SimpleMaterial(color: color, roughness: 0.53, isMetallic: false)])
                    let offset = Float(column) * (width + 0.002)
                    block.position = [acrossX ? 0 : offset, stageHeight + (Float(row) + 0.5) * height, acrossX ? offset : 0]
                    if !acrossX { block.orientation = simd_quatf(angle: .pi / 2, axis: [0, 1, 0]) }
                    block.collision = CollisionComponent(shapes: [shape])
                    var body = PhysicsBodyComponent(shapes: [shape], mass: 0.085, material: material)
                    body.isContinuousCollisionDetectionEnabled = true
                    block.physicsBody = body
                    block.physicsMotion = PhysicsMotionComponent()
                    root.addChild(block)
                    planks[ObjectIdentifier(block)] = Plank(entity: block, axis: axis)
                }
            }

            let crown = makeCrown()
            crown.position = [0, stageHeight + Float(levels) * height + 0.027, 0]
            crownStart = crown.position
            root.addChild(crown)
            self.crown = crown
        }

        private func makeCrown() -> ModelEntity {
            let gold = SimpleMaterial(color: UIColor(red: 1, green: 0.68, blue: 0.19, alpha: 1), roughness: 0.26, isMetallic: true)
            let crown = ModelEntity()
            let band = ModelEntity(mesh: .generateBox(size: [0.150, 0.027, 0.095], cornerRadius: 0.008), materials: [gold])
            band.position.y = -0.012
            crown.addChild(band)
            for point in -1...1 {
                let outer = point != 0
                let peak = ModelEntity(mesh: .generateBox(size: [0.025, outer ? 0.037 : 0.052, 0.027], cornerRadius: 0.008), materials: [gold])
                peak.position = [Float(point) * 0.045, outer ? 0.013 : 0.021, 0.030]
                peak.orientation = simd_quatf(angle: Float(-point) * 0.35, axis: [0, 0, 1])
                crown.addChild(peak)
            }
            let shape = ShapeResource.generateBox(size: [0.15, 0.052, 0.095])
            crown.collision = CollisionComponent(shapes: [shape])
            var body = PhysicsBodyComponent(shapes: [shape], mass: 0.032,
                                            material: .generate(friction: 0.54, restitution: 0.08))
            body.isContinuousCollisionDetectionEnabled = true
            crown.physicsBody = body
            crown.physicsMotion = PhysicsMotionComponent()
            return crown
        }

        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            guard let view, isInteractive, !isZooming else { return }
            switch gesture.state {
            case .began:
                let translation = gesture.translation(in: view)
                let location = gesture.location(in: view)
                let start = CGPoint(x: location.x - translation.x, y: location.y - translation.y)
                if !didFall, let hit = view.entity(at: start), let plank = planks[ObjectIdentifier(hit)] {
                    panMode = .plank
                    beginDrag(plank, on: view)
                } else {
                    panMode = .camera
                }
                updatePan(gesture, in: view)
            case .changed:
                updatePan(gesture, in: view)
            case .ended:
                updatePan(gesture, in: view)
                if panMode == .plank { finishDrag(cancel: false) }
                panMode = nil
            case .cancelled, .failed:
                if panMode == .plank { finishDrag(cancel: true) }
                panMode = nil
            default:
                break
            }
        }

        private func updatePan(_ gesture: UIPanGestureRecognizer, in view: ARView) {
            let translation = gesture.translation(in: view)
            switch panMode {
            case .plank:
                drag(translation)
            case .camera:
                cameraAngle -= Float(translation.x) * 0.012
                cameraAngle.formTruncatingRemainder(dividingBy: 2 * .pi)
                gesture.setTranslation(.zero, in: view)
                updateCamera()
            case nil:
                break
            }
        }

        @objc private func handlePinch(_ gesture: UIPinchGestureRecognizer) {
            guard isInteractive else { return }
            switch gesture.state {
            case .began:
                panMode = nil
                finishDrag(cancel: true)
                isZooming = true
                updateZoom(gesture)
            case .changed:
                updateZoom(gesture)
            case .ended:
                updateZoom(gesture)
                isZooming = false
            case .cancelled, .failed:
                isZooming = false
            default:
                break
            }
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer) -> Bool {
            gestureRecognizer is UIPinchGestureRecognizer && otherGestureRecognizer is UIPanGestureRecognizer
                && otherGestureRecognizer.view === view
        }

        private func updateZoom(_ gesture: UIPinchGestureRecognizer) {
            let scale = Float(gesture.scale)
            guard isZooming, scale.isFinite, scale > 0 else { return }
            cameraDistance = min(cameraDistanceLimits.upperBound,
                                 max(cameraDistanceLimits.lowerBound, cameraDistance / scale))
            gesture.scale = 1
            updateCamera()
        }

        private func updateCamera() {
            let rotation = simd_quatf(angle: cameraAngle, axis: [0, 1, 0])
            let offset = rotation.act(defaultCameraOffset) * cameraDistance
            camera?.look(at: cameraFocus, from: cameraFocus + offset, relativeTo: nil)
        }

        private func beginDrag(_ plank: Plank, on view: ARView) {
            guard warmup <= 0, pull == nil, settling == nil,
                  let origin = view.project(plank.entity.position),
                  let end = view.project(plank.entity.position + plank.axis * length) else { return }
            let direction = SIMD2<Float>(Float(end.x - origin.x), Float(end.y - origin.y))
            let span = simd_length(direction)
            guard span > 8 else { return }

            plank.entity.physicsBody?.mode = .kinematic
            plank.entity.physicsMotion = PhysicsMotionComponent()
            pull = Pull(plank: plank, directionOnScreen: direction / span, pointsPerMeter: span / length,
                        origin: plank.entity.position)
            SoundHapticsManager.shared.tap()
        }

        private func drag(_ translation: CGPoint) {
            guard var pull, pull.phase == .dragging else { return }
            let screenDelta = SIMD2<Float>(Float(translation.x), Float(translation.y))
            let distance = simd_dot(screenDelta, pull.directionOnScreen) / pull.pointsPerMeter
            pull.target = min(clearance, max(-clearance, distance))
            self.pull = pull
        }

        private func finishDrag(cancel: Bool) {
            guard var pull, pull.phase == .dragging else { return }
            if !cancel && abs(pull.target) >= clearance * 0.96 {
                pull.target = pull.target < 0 ? -clearance : clearance
                pull.phase = .extracting
            } else {
                pull.target = 0
                pull.phase = .returning
            }
            self.pull = pull
            report?(.settling)
        }

        private func step(_ delta: Float) {
            guard !didFall, let crown else { return }
            if warmup > 0 {
                warmup -= delta
                return
            }

            let shift = crown.position - crownStart
            if shift.y < -0.092 || simd_length(SIMD2<Float>(shift.x, shift.z)) > 0.26 {
                didFall = true
                if let plank = pull?.plank.entity {
                    plank.physicsMotion = PhysicsMotionComponent()
                    plank.physicsBody?.mode = .dynamic
                }
                pull = nil
                settling = nil
                report?(.fallen)
                return
            }

            if let pull { advance(pull) }
            if var settling {
                settling.elapsed += delta
                let motion = crown.physicsMotion ?? PhysicsMotionComponent()
                if simd_length(motion.linearVelocity) < 0.032 && simd_length(motion.angularVelocity) < 0.35 {
                    settling.quiet += delta
                } else {
                    settling.quiet = 0
                }
                if (settling.elapsed >= 0.85 && settling.quiet >= 0.35) || settling.elapsed >= 2.3 {
                    self.settling = nil
                    report?(settling.didRemove ? .pulled : .ready)
                } else {
                    self.settling = settling
                }
            }
        }

        private func advance(_ pull: Pull) {
            let entity = pull.plank.entity
            let traveled = simd_dot(entity.position - pull.origin, pull.plank.axis)
            let remaining = pull.target - traveled
            let speed = min(0.68, max(-0.68, remaining * 13))
            entity.physicsMotion = PhysicsMotionComponent(linearVelocity: pull.plank.axis * speed)

            if abs(remaining) < 0.004 && pull.phase != .dragging {
                let didRemove = pull.phase == .extracting
                if didRemove {
                    planks[ObjectIdentifier(entity)] = nil
                    entity.removeFromParent()
                } else {
                    entity.physicsMotion = PhysicsMotionComponent()
                    entity.physicsBody?.mode = .dynamic
                }
                self.pull = nil
                settling = Settling(didRemove: didRemove)
            } else if abs(remaining) < 0.004 && abs(traveled) >= clearance * 0.98 {
                finishDrag(cancel: false)
            }
        }
    }
}
