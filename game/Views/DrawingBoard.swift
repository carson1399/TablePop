import PencilKit
import SwiftUI

struct DrawingBoard: View {
    let lang: AppLanguage

    @Environment(\.verticalSizeClass) private var verticalSize
    @StateObject private var drawing = DrawingSession()

    var body: some View {
        if verticalSize == .compact {
            HStack(spacing: 8) {
                canvas
                VStack(spacing: 4) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 0), count: 3), spacing: 0) {
                        ForEach(DrawingInk.allCases, content: swatch)
                    }
                    brushSize
                    HStack(spacing: 0) {
                        eraser
                        undo
                        redo
                        clear
                    }
                }
                .frame(width: 178)
                .padding(.vertical, 4)
                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
            }
        } else {
            VStack(spacing: 8) {
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        ForEach(DrawingInk.allCases, content: swatch)
                    }
                    HStack(spacing: 0) {
                        brushSize
                        Spacer(minLength: 0)
                        eraser
                        undo
                        redo
                        clear
                    }
                }
                .padding(.horizontal, 4)
                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 16))
                canvas
            }
        }
    }

    private var canvas: some View {
        PencilCanvas(view: drawing.canvas)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(.white)
            .clipShape(RoundedRectangle(cornerRadius: 16))
    }

    private func swatch(_ ink: DrawingInk) -> some View {
        let selected = drawing.ink == ink && !drawing.isErasing
        return Button {
            drawing.useInk(ink)
        } label: {
            Circle()
                .fill(Color(uiColor: ink.color))
                .frame(width: 25, height: 25)
                .overlay { Circle().strokeBorder(.white.opacity(selected ? 1 : 0.38), lineWidth: selected ? 2 : 1) }
                .padding(4)
                .overlay { Circle().strokeBorder(.white.opacity(selected ? 1 : 0), lineWidth: 1.5) }
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(ink.title(lang))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("drawing-color-\(ink.rawValue)")
    }

    private var brushSize: some View {
        Menu {
            ForEach(DrawingWidth.allCases) { width in
                Button {
                    drawing.useWidth(width)
                } label: {
                    if drawing.width == width {
                        Label(width.title(lang), systemImage: "checkmark")
                    } else {
                        Text(width.title(lang))
                    }
                }
                .accessibilityIdentifier("drawing-width-\(width.rawValue)")
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(.white)
                    .frame(width: drawing.width.points, height: drawing.width.points)
                Text(t("Size", "粗细"))
                Image(systemName: "chevron.down")
                    .font(.caption2.weight(.bold))
            }
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .accessibilityLabel(t("Brush Size", "画笔粗细"))
        .accessibilityValue(drawing.width.title(lang))
        .accessibilityIdentifier("drawing-width")
    }

    private var eraser: some View {
        toolButton(t("Eraser", "橡皮擦"), icon: "eraser.fill", id: "drawing-eraser", selected: drawing.isErasing) {
            drawing.toggleEraser()
        }
    }

    private var undo: some View {
        toolButton(t("Undo", "撤销"), icon: "arrow.uturn.backward", id: "drawing-undo") {
            drawing.undo()
        }
        .disabled(!drawing.canUndo)
    }

    private var redo: some View {
        toolButton(t("Redo", "重做"), icon: "arrow.uturn.forward", id: "drawing-redo") {
            drawing.redo()
        }
        .disabled(!drawing.canRedo)
    }

    private var clear: some View {
        toolButton(t("Clear Drawing", "清空画板"), icon: "trash", id: "drawing-clear") {
            drawing.clear()
        }
        .disabled(!drawing.hasInk)
    }

    private func toolButton(_ title: String, icon: String, id: String, selected: Bool = false,
                            action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(selected ? PCColor.deepPurple : .white)
                .frame(width: 34, height: 34)
                .background(selected ? PCColor.brightYellow : .clear, in: RoundedRectangle(cornerRadius: 10))
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PCPressButtonStyle())
        .accessibilityLabel(title)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier(id)
    }

    private func t(_ en: String, _ zh: String) -> String { L10n.t(en, zh, lang: lang) }
}

private enum DrawingInk: String, CaseIterable, Identifiable {
    case black, red, orange, green, blue, purple

    var id: Self { self }

    var color: UIColor {
        switch self {
        case .black: return UIColor(Color(hex: "252334"))
        case .red: return UIColor(Color(hex: "DC304A"))
        case .orange: return UIColor(Color(hex: "EA870B"))
        case .green: return UIColor(Color(hex: "238451"))
        case .blue: return UIColor(Color(hex: "2666D2"))
        case .purple: return UIColor(Color(hex: "8742BE"))
        }
    }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .black: return L10n.t("Black", "黑色", lang: lang)
        case .red: return L10n.t("Red", "红色", lang: lang)
        case .orange: return L10n.t("Orange", "橙色", lang: lang)
        case .green: return L10n.t("Green", "绿色", lang: lang)
        case .blue: return L10n.t("Blue", "蓝色", lang: lang)
        case .purple: return L10n.t("Purple", "紫色", lang: lang)
        }
    }
}

private enum DrawingWidth: String, CaseIterable, Identifiable {
    case thin, medium, thick

    var id: Self { self }
    var points: CGFloat {
        switch self {
        case .thin: return 3
        case .medium: return 7
        case .thick: return 14
        }
    }

    func title(_ lang: AppLanguage) -> String {
        switch self {
        case .thin: return L10n.t("Thin", "细", lang: lang)
        case .medium: return L10n.t("Medium", "中", lang: lang)
        case .thick: return L10n.t("Thick", "粗", lang: lang)
        }
    }
}

private final class DrawingCanvasView: PKCanvasView {
    let history = UndoManager()
    override var undoManager: UndoManager? { history }
}

private struct PencilCanvas: UIViewRepresentable {
    let view: DrawingCanvasView

    func makeUIView(context: Context) -> DrawingCanvasView { view }
    func updateUIView(_ uiView: DrawingCanvasView, context: Context) {}
}

@MainActor
private final class DrawingSession: NSObject, ObservableObject, PKCanvasViewDelegate {
    let canvas = DrawingCanvasView()

    @Published private(set) var ink: DrawingInk = .black
    @Published private(set) var width: DrawingWidth = .medium
    @Published private(set) var isErasing = false
    @Published private(set) var hasInk = false
    @Published private(set) var canUndo = false
    @Published private(set) var canRedo = false

    override init() {
        super.init()
        canvas.backgroundColor = .white
        canvas.overrideUserInterfaceStyle = .light
        canvas.drawingPolicy = .anyInput
        canvas.isScrollEnabled = false
        canvas.bounces = false
        canvas.accessibilityIdentifier = "expansion-canvas"
        canvas.delegate = self
        updateTool()
    }

    func useInk(_ ink: DrawingInk) {
        self.ink = ink
        isErasing = false
        updateTool()
    }

    func useWidth(_ width: DrawingWidth) {
        self.width = width
        isErasing = false
        updateTool()
    }

    func toggleEraser() {
        isErasing.toggle()
        updateTool()
    }

    func undo() {
        canvas.history.undo()
        refreshControls()
    }

    func redo() {
        canvas.history.redo()
        refreshControls()
    }

    func clear() {
        guard hasInk else { return }
        replaceDrawing(with: PKDrawing())
    }

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        DispatchQueue.main.async { [weak self] in self?.refreshControls() }
    }

    func canvasViewDidEndUsingTool(_ canvasView: PKCanvasView) {
        DispatchQueue.main.async { [weak self] in self?.refreshControls() }
    }

    private func replaceDrawing(with drawing: PKDrawing) {
        let previous = canvas.drawing
        canvas.history.registerUndo(withTarget: self) { target in target.replaceDrawing(with: previous) }
        canvas.drawing = drawing
        refreshControls()
    }

    private func updateTool() {
        if isErasing {
            canvas.tool = PKEraserTool(.bitmap)
        } else if #available(iOS 17, *) {
            canvas.tool = PKInkingTool(.monoline, color: ink.color, width: width.points)
        } else {
            canvas.tool = PKInkingTool(.pen, color: ink.color, width: width.points)
        }
    }

    private func refreshControls() {
        let content = !canvas.drawing.strokes.isEmpty
        if hasInk != content { hasInk = content }
        if canUndo != canvas.history.canUndo { canUndo = canvas.history.canUndo }
        if canRedo != canvas.history.canRedo { canRedo = canvas.history.canRedo }
    }
}
