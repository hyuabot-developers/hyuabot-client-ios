//
//  IndoorFloorView.swift
//  hyuabot
//

import UIKit

/// The colours of a floor drawing. All are dynamic, so one drawing pass follows light and dark mode.
enum IndoorFloorStyle {
    static let background = SettingsStyle.Color.background
    static let corridor = SettingsStyle.Color.card
    static let room = SettingsStyle.Color.accentFill
    static let plain = SettingsStyle.Color.segmentBackground
    static let outline = SettingsStyle.Color.checkboxBorder
    static let label = SettingsStyle.Color.text
    static let icon = SettingsStyle.Color.secondaryText
    static let selected = SettingsStyle.Color.accent
    static let onSelected = SettingsStyle.Color.onAccent
    static let pin = SettingsStyle.Color.danger
}

/// Draws one floor from its vector data. The view is as large as the screen area and redraws for the current
/// zoom and offset, so shapes and labels stay sharp at every zoom and the labels keep their size.
private final class IndoorFloorCanvas: UIView {
    var floor: IndoorFloor? {
        didSet {
            measured.removeAll()
            placed = nil
            let spaces = floor?.spaces ?? []
            boxes = spaces.map { space in
                space.rooms.indices.map { index in
                    let others = space.rooms.indices.filter { $0 != index }.map { space.rooms[$0].point }
                    return IndoorMapLogic.labelBox(polygon: space.polygon, point: space.rooms[index].point, others: others)
                }
            }
            spaceBounds = spaces.map { IndoorMapLogic.bounds($0.polygon + $0.rooms.map(\.point)) }
            corridorBounds = (floor?.corridors ?? []).map { IndoorMapLogic.bounds($0) }
        }
    }

    /// The room around every label point, in pixels: per space, per room of it.
    private var boxes: [[CGSize]] = []
    /// What every space and every corridor covers, in pixels; one outside the view is not drawn.
    private var spaceBounds: [CGRect?] = []
    private var corridorBounds: [CGRect?] = []

    /// A label as it is drawn: its lines with their sizes.
    private struct PlacedLabel {
        let label: IndoorRoomLabel
        let sizes: [CGSize]
        var height: CGFloat { sizes.reduce(0) { $0 + $1.height } }
    }

    /// The labels of every room for one zoom: per space, per room of it. They depend on the zoom and not on
    /// the position, so a pan draws them again without wrapping or measuring anything.
    private var placed: (scale: CGFloat, labels: [[PlacedLabel?]])?

    var selected: IndoorRoomHit?
    /// How far above the label point the pin stands: clear of the top of the chosen room's label.
    private var pinLift: CGFloat = 5
    /// Sizes of label lines already measured, by font scale and text. Emptied when it grows past `measuredLimit`.
    private var measured: [String: CGSize] = [:]
    private static let measuredLimit = 2000
    /// The label fonts by their share of the normal size.
    private var fonts: [CGFloat: UIFont] = [:]
    /// Points per floor pixel, and the floor origin in view coordinates.
    var scale: CGFloat = 1
    var origin: CGPoint = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = true
        contentMode = .redraw
        backgroundColor = IndoorFloorStyle.background
        registerForTraitChanges([UITraitUserInterfaceStyle.self]) { (view: Self, _) in view.setNeedsDisplay() }
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: Self, _) in
            view.measured.removeAll()
            view.fonts.removeAll()
            view.placed = nil
            view.setNeedsDisplay()
        }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func viewPoint(_ point: IndoorPoint) -> CGPoint {
        CGPoint(x: CGFloat(point.x) * scale + origin.x, y: CGFloat(point.y) * scale + origin.y)
    }

    func floorPoint(_ point: CGPoint) -> CGPoint {
        guard scale > 0 else { return .zero }
        return CGPoint(x: (point.x - origin.x) / scale, y: (point.y - origin.y) / scale)
    }

    private func path(_ polygon: [IndoorPoint]) -> UIBezierPath? {
        guard polygon.count >= 3 else { return nil }
        let path = UIBezierPath()
        path.move(to: viewPoint(polygon[0]))
        polygon.dropFirst().forEach { path.addLine(to: viewPoint($0)) }
        path.close()
        return path
    }

    override func draw(_ rect: CGRect) {
        IndoorFloorStyle.background.setFill()
        UIRectFill(rect)
        guard let floor else { return }
        // What is in view, in pixels, with room for outlines, labels and glyphs that reach past their shape.
        let corner = floorPoint(rect.origin)
        let visible = CGRect(x: corner.x, y: corner.y, width: rect.width / max(scale, 0.01), height: rect.height / max(scale, 0.01))
            .insetBy(dx: -40 / max(scale, 0.01), dy: -40 / max(scale, 0.01))
        IndoorFloorStyle.corridor.setFill()
        for (index, corridor) in floor.corridors.enumerated() where isVisible(corridorBounds, index, in: visible) {
            path(corridor)?.fill()
        }
        drawSpaces(floor, in: visible)
        drawLabels(floor, in: visible)
        drawPin(floor)
    }

    private func isVisible(_ bounds: [CGRect?], _ index: Int, in visible: CGRect) -> Bool {
        guard bounds.indices.contains(index), let rect = bounds[index] else { return false }
        // A shape can be a line or a single point, which `intersects` would leave out.
        return visible.intersects(rect.insetBy(dx: -1, dy: -1))
    }

    private func drawSpaces(_ floor: IndoorFloor, in visible: CGRect) {
        for (index, space) in floor.spaces.enumerated() where isVisible(spaceBounds, index, in: visible) {
            guard let shape = path(space.polygon) else { continue }
            let isSelected = index == selected?.space
            let fill = isSelected ? IndoorFloorStyle.selected : (space.kind == .room ? IndoorFloorStyle.room : IndoorFloorStyle.plain)
            fill.setFill()
            shape.fill()
            IndoorFloorStyle.outline.setStroke()
            shape.lineWidth = 1
            shape.lineJoinStyle = .round
            shape.stroke()
            if let symbol = Self.symbol(space.kind) { drawSymbol(symbol, in: shape.bounds) }
        }
    }

    private static func symbol(_ kind: IndoorSpaceKind) -> String? {
        switch kind {
        case .toilet: "toilet"
        case .stairs: "figure.stairs"
        case .elevator: "arrow.up.arrow.down"
        default: nil
        }
    }

    /// The glyph shrinks with the shape and is left out when the shape is too small to hold it.
    private func drawSymbol(_ name: String, in bounds: CGRect) {
        let side = min(18, min(bounds.width, bounds.height) - 4)
        guard side >= 9 else { return }
        let configuration = UIImage.SymbolConfiguration(pointSize: side * 0.8, weight: .medium)
        guard let image = UIImage(systemName: name, withConfiguration: configuration)?
            .withTintColor(IndoorFloorStyle.icon.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal) else { return }
        let size = image.size
        image.draw(at: CGPoint(x: bounds.midX - size.width / 2, y: bounds.midY - size.height / 2))
    }

    private func labelFont(_ scale: CGFloat) -> UIFont {
        if let font = fonts[scale] { return font }
        let font = SettingsStyle.monospacedDigitFont(10 * scale, bold: true)
        fonts[scale] = font
        return font
    }

    /// The size of one line of a label; kept, because the same names are measured again at every zoom.
    private func measure(_ text: String, _ scale: CGFloat) -> CGSize {
        let key = "\(scale)|\(text)"
        if let size = measured[key] { return size }
        let size = (text as NSString).size(withAttributes: [.font: labelFont(scale)])
        if measured.count >= Self.measuredLimit { measured.removeAll(keepingCapacity: true) }
        measured[key] = size
        return size
    }

    private func place(_ label: IndoorRoomLabel) -> PlacedLabel {
        PlacedLabel(label: label, sizes: label.lines.map { measure($0, label.fontScale) })
    }

    /// The labels for the current zoom, worked out once per zoom.
    private func labels(_ floor: IndoorFloor) -> [[PlacedLabel?]] {
        if let placed, placed.scale == scale { return placed.labels }
        let labels = floor.spaces.enumerated().map { index, space -> [PlacedLabel?] in
            guard !space.polygon.isEmpty, boxes.indices.contains(index) else { return [] }
            return space.rooms.enumerated().map { position, room in
                let box = CGSize(width: boxes[index][position].width * scale, height: boxes[index][position].height * scale)
                return IndoorMapLogic.roomLabel(name: room.name, number: room.number, box: box, measure: measure).map(place)
            }
        }
        placed = (scale, labels)
        return labels
    }

    private func drawLabels(_ floor: IndoorFloor, in visible: CGRect) {
        pinLift = 5
        let labels = labels(floor)
        for (index, space) in floor.spaces.enumerated() where !space.rooms.isEmpty {
            let isSelected = index == selected?.space
            guard isSelected || isVisible(spaceBounds, index, in: visible) else { continue }
            guard !space.polygon.isEmpty, labels.indices.contains(index), labels[index].count == space.rooms.count else {
                space.rooms.forEach { drawDotLabel($0, chosen: isSelected && $0 == selected?.room) }
                continue
            }
            let color = isSelected ? IndoorFloorStyle.onSelected : IndoorFloorStyle.label
            for (position, room) in space.rooms.enumerated() {
                // The chosen room always says which it is.
                let chosen = isSelected && room == selected?.room
                let fallback = chosen ? place(IndoorRoomLabel(lines: [room.number], fontScale: 1)) : nil
                guard let label = labels[index][position] ?? fallback else { continue }
                draw(label, at: viewPoint(room.point), color: color)
                if chosen { pinLift = max(pinLift, label.height / 2 - 1) }
            }
        }
    }

    /// The lines of a label, each centred on the label point and the whole centred on it.
    private func draw(_ placed: PlacedLabel, at centre: CGPoint, color: UIColor) {
        let attributes: [NSAttributedString.Key: Any] = [.font: labelFont(placed.label.fontScale), .foregroundColor: color]
        var top = centre.y - placed.height / 2
        for (line, size) in zip(placed.label.lines, placed.sizes) {
            (line as NSString).draw(at: CGPoint(x: centre.x - size.width / 2, y: top), withAttributes: attributes)
            top += size.height
        }
    }

    /// A room without a shape: a dot marks the position; the number shows once zoomed in.
    private func drawDotLabel(_ room: IndoorRoom, chosen: Bool) {
        let centre = viewPoint(room.point)
        let dot = UIBezierPath(ovalIn: CGRect(x: centre.x - 3, y: centre.y - 3, width: 6, height: 6))
        (chosen ? IndoorFloorStyle.selected : IndoorFloorStyle.icon).setFill()
        dot.fill()
        guard chosen || scale >= 1.2 else { return }
        let text = room.number
        let attributes: [NSAttributedString.Key: Any] = [.font: labelFont(1), .foregroundColor: IndoorFloorStyle.label]
        (text as NSString).draw(at: CGPoint(x: centre.x - measure(text, 1).width / 2, y: centre.y + 4), withAttributes: attributes)
    }

    /// A pin standing on the chosen room's label point.
    private func drawPin(_ floor: IndoorFloor) {
        guard let selected else { return }
        let configuration = UIImage.SymbolConfiguration(pointSize: 26, weight: .semibold)
        guard let image = UIImage(systemName: "mappin", withConfiguration: configuration)?
            .withTintColor(IndoorFloorStyle.pin.resolvedColor(with: traitCollection), renderingMode: .alwaysOriginal) else { return }
        let anchor = viewPoint(selected.room.point)
        let size = image.size
        image.draw(at: CGPoint(x: anchor.x - size.width / 2, y: anchor.y - size.height - pinLift))
    }
}

/// A room of the floor for VoiceOver; activating it chooses the room.
private final class IndoorRoomAccessibilityElement: UIAccessibilityElement {
    /// The room in the frame of the stored floor.
    var hit: IndoorRoomHit?
    /// Where the room is drawn, in the pixels of the drawn floor.
    var point = IndoorPoint(x: 0, y: 0)
    var onActivate: (() -> Void)?

    override func accessibilityActivate() -> Bool {
        onActivate?()
        return true
    }
}

/// One floor with pinch-zoom and pan. A transparent scroll view on top supplies the gestures, their inertia
/// and the bounce; the canvas underneath redraws for the scroll view's zoom and offset.
final class IndoorFloorView: UIView, UIScrollViewDelegate {
    /// A tap on a room, or nil for a tap on anything else.
    var onTapRoom: ((IndoorRoomHit?) -> Void)?
    /// The height at the bottom that another view covers; the floor can be panned clear of it.
    var bottomCover: CGFloat = 0 {
        didSet { if bottomCover != oldValue { centreContent() } }
    }

    /// The floor as stored. Everything this view takes and gives is in the frame of the stored floor; the
    /// quarter turn is applied only to what the canvas draws.
    private(set) var floor: IndoorFloor?
    /// The largest floor width and height of the building, which decide the turn for all of its floors.
    private var extent: CGSize = .zero
    private var isTurned = false
    private var chosen: IndoorRoomHit?
    /// One element per room of the floor, in number order; made once per floor and moved with the drawing.
    private var roomElements: [IndoorRoomAccessibilityElement] = []
    private let canvas = IndoorFloorCanvas()
    private let scrollView = UIScrollView()
    private let zoomProxy = UIView()
    private var baseScale: CGFloat = 1
    private var laidOutSize: CGSize = .zero
    /// The floor rectangle, in pixels, to show once the view has a size.
    private var pendingFocus: CGRect?
    private var lastFocus: CGRect?
    private static let padding: CGFloat = 16
    private static let maximumZoom: CGFloat = 10

    var selected: IndoorRoomHit? {
        get { chosen }
        set {
            chosen = newValue
            canvas.selected = shown(newValue)
            canvas.setNeedsDisplay()
            updateElementTraits()
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        addSubview(canvas)
        addSubview(scrollView)
        scrollView.backgroundColor = .clear
        scrollView.delegate = self
        scrollView.showsVerticalScrollIndicator = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.minimumZoomScale = 1
        scrollView.maximumZoomScale = Self.maximumZoom
        scrollView.bouncesZoom = true
        scrollView.addSubview(zoomProxy)
        let tap = UITapGestureRecognizer(target: self, action: #selector(tapped(_:)))
        let doubleTap = UITapGestureRecognizer(target: self, action: #selector(doubleTapped(_:)))
        doubleTap.numberOfTapsRequired = 2
        // A double tap zooms only; it does not choose or drop a room on the way.
        tap.require(toFail: doubleTap)
        scrollView.addGestureRecognizer(tap)
        scrollView.addGestureRecognizer(doubleTap)
        accessibilityIdentifier = "map.indoor.floor"
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    /// Shows a floor. `focus` is the part of it, in pixels, to zoom to; nil shows everything drawn on the floor.
    /// The building decides whether its floors are shown turned.
    func show(_ floor: IndoorFloor, of building: IndoorBuilding, selected: IndoorRoomHit? = nil, focus: CGRect? = nil) {
        let focus = focus ?? IndoorMapLogic.contentBounds(floor)?.insetBy(dx: -12, dy: -12)
        self.floor = floor
        extent = IndoorTurnLogic.extent(building)
        chosen = selected
        roomElements = []
        pendingFocus = focus
        lastFocus = focus
        laidOutSize = .zero
        setNeedsLayout()
        canvas.setNeedsDisplay()
    }

    /// The rectangle around a room: about a third of the floor, so the neighbours stay in view.
    static func focus(on room: IndoorRoom, of floor: IndoorFloor) -> CGRect {
        let side = CGFloat(max(floor.width, floor.height)) * 0.36
        return CGRect(x: CGFloat(room.x) - side / 2, y: CGFloat(room.y) - side / 2, width: side, height: side)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        canvas.frame = bounds
        scrollView.frame = bounds
        guard let floor, bounds.width > 0, bounds.height > 0 else { return }
        if laidOutSize != bounds.size {
            laidOutSize = bounds.size
            // Decided again for every size of the view: a turn of the device or a split view can change it.
            isTurned = IndoorTurnLogic.isTurned(extent: extent, view: bounds.size)
            let drawn = isTurned ? IndoorTurnLogic.turned(floor) : floor
            canvas.floor = drawn
            canvas.selected = shown(chosen)
            makeRoomElements(floor)
            let fit = min(
                (bounds.width - Self.padding * 2) / CGFloat(max(1, drawn.width)),
                (bounds.height - Self.padding * 2) / CGFloat(max(1, drawn.height))
            )
            baseScale = max(0.01, fit)
            scrollView.setZoomScale(1, animated: false)
            let size = CGSize(width: CGFloat(drawn.width) * baseScale, height: CGFloat(drawn.height) * baseScale)
            zoomProxy.frame = CGRect(origin: .zero, size: size)
            scrollView.contentSize = size
            pendingFocus = pendingFocus ?? lastFocus
        }
        centreContent()
        if let focus = pendingFocus {
            pendingFocus = nil
            zoom(to: focus, animated: false)
        }
        syncCanvas()
    }

    /// A room as the canvas draws it: at its turned place when the floor is turned.
    private func shown(_ hit: IndoorRoomHit?) -> IndoorRoomHit? {
        guard isTurned, let hit, let floor else { return hit }
        return IndoorRoomHit(space: hit.space, room: IndoorTurnLogic.turned(hit.room, height: floor.height))
    }

    /// `focus` is in the pixels of the stored floor.
    private func zoom(to focus: CGRect, animated: Bool) {
        let focus = isTurned ? IndoorTurnLogic.turned(focus, height: floor?.height ?? 0) : focus
        let target = CGRect(
            x: focus.minX * baseScale, y: focus.minY * baseScale, width: focus.width * baseScale, height: focus.height * baseScale
        )
        scrollView.zoom(to: target, animated: animated)
        centreContent()
    }

    /// Keeps a floor that is smaller than the view in the middle of it.
    private func centreContent() {
        let size = zoomProxy.frame.size
        let horizontal = max(Self.padding, (bounds.width - size.width) / 2)
        let vertical = max(Self.padding, (bounds.height - size.height) / 2)
        let inset = UIEdgeInsets(top: vertical, left: horizontal, bottom: max(vertical, Self.padding + bottomCover), right: horizontal)
        if scrollView.contentInset != inset { scrollView.contentInset = inset }
    }

    private func syncCanvas() {
        canvas.scale = baseScale * scrollView.zoomScale
        canvas.origin = CGPoint(x: -scrollView.contentOffset.x, y: -scrollView.contentOffset.y)
        canvas.setNeedsDisplay()
        for element in roomElements {
            let centre = canvas.viewPoint(element.point)
            element.accessibilityFrameInContainerSpace = CGRect(x: centre.x - 22, y: centre.y - 22, width: 44, height: 44)
        }
    }

    func viewForZooming(in scrollView: UIScrollView) -> UIView? { zoomProxy }

    func scrollViewDidScroll(_ scrollView: UIScrollView) { syncCanvas() }

    func scrollViewDidZoom(_ scrollView: UIScrollView) {
        centreContent()
        syncCanvas()
    }

    @objc
    private func tapped(_ gesture: UITapGestureRecognizer) {
        guard let floor else { return }
        let drawn = canvas.floorPoint(gesture.location(in: canvas))
        let point = isTurned ? IndoorTurnLogic.restored(drawn, height: floor.height) : drawn
        onTapRoom?(IndoorMapLogic.room(at: point, on: floor, tolerance: 16 / max(canvas.scale, 0.01)))
    }

    @objc
    private func doubleTapped(_ gesture: UITapGestureRecognizer) {
        let zoomedIn = scrollView.zoomScale > Self.maximumZoom / 2
        let scale = zoomedIn ? 1 : min(Self.maximumZoom, scrollView.zoomScale * 2)
        let point = gesture.location(in: zoomProxy)
        let size = CGSize(width: bounds.width / scale, height: bounds.height / scale)
        let target = CGRect(x: point.x - size.width / 2, y: point.y - size.height / 2, width: size.width, height: size.height)
        scrollView.zoom(to: target, animated: true)
    }

    // MARK: Accessibility

    override var isAccessibilityElement: Bool {
        get { false }
        set { _ = newValue }
    }

    /// Every room of the floor, in number order, at its place on the screen.
    override var accessibilityElements: [Any]? {
        get { roomElements }
        set { _ = newValue }
    }

    /// Made when a floor is shown or turned; the frames follow in `syncCanvas`, the traits with the selection.
    private func makeRoomElements(_ floor: IndoorFloor) {
        let hits = floor.spaces.enumerated().flatMap { index, space in space.rooms.map { IndoorRoomHit(space: index, room: $0) } }
        roomElements = hits.sorted { MapCatalogLogic.numberPrecedes($0.room.number, $1.room.number) }.map { hit in
            let element = IndoorRoomAccessibilityElement(accessibilityContainer: self)
            element.hit = hit
            element.point = shown(hit)?.room.point ?? hit.room.point
            element.accessibilityLabel = MapSearchLogic.cardTitle(number: hit.room.number, name: hit.room.name)
            element.onActivate = { [weak self] in self?.onTapRoom?(hit) }
            return element
        }
        updateElementTraits()
    }

    private func updateElementTraits() {
        for element in roomElements { element.accessibilityTraits = element.hit == chosen ? [.button, .selected] : .button }
    }
}
