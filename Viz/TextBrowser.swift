import SwiftUI

struct TextBrowser: View {
    private enum Section: String { case look, style, motion, timing }
    @Bindable var model: EditorModel
    @State private var selectedID: UUID?
    @State private var showFonts = false
    @State private var selectedSection: Section = .look
    @Environment(\.dismiss) private var dismiss

    init(model: EditorModel, selectedID: UUID? = nil) {
        self.model = model
        _selectedID = State(initialValue: selectedID)
        #if DEBUG
        if ProcessInfo.processInfo.arguments.last == "fonts" { _showFonts = State(initialValue: true) }
        if ProcessInfo.processInfo.arguments.last == "textAnimation" { _selectedSection = State(initialValue: .motion) }
        if ProcessInfo.processInfo.arguments.last == "textStyle" { _selectedSection = State(initialValue: .style) }
        if ProcessInfo.processInfo.arguments.last == "textTiming" { _selectedSection = State(initialValue: .timing) }
        #endif
    }

    private var layer: TextLayer? { model.project.textLayers.first { $0.id == selectedID } }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: VizSpacing.s12) {
                    if model.project.textLayers.isEmpty {
                        Button { selectedID = model.addText() } label: { Label("Add Text", systemImage: "plus") }
                            .buttonStyle(VizButtonStyles.Primary())
                    }
                    if model.project.textLayers.isEmpty {
                        VizComponents.EmptyState(symbol: "textformat", title: "Add words to your video", message: "Your text stays editable after you save.")
                    } else {
                        if model.project.textLayers.count > 1 {
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: VizSpacing.s8) {
                                    ForEach(model.project.textLayers) { item in
                                        Button(item.text.isEmpty ? "Text" : item.text) { selectedID = item.id }
                                            .font(VizTypography.caption).lineLimit(1).padding(VizSpacing.s12)
                                            .background(item.id == selectedID ? VizColors.surfaceSelected : VizColors.surfaceElevated,
                                                        in: RoundedRectangle(cornerRadius: VizCorners.small))
                                    }
                                }
                            }
                        }
                        if let layer {
                            HStack(alignment: .top, spacing: VizSpacing.s8) {
                                TextField("Enter text", text: binding(\.text, fallback: ""), axis: .vertical)
                                    .lineLimit(1...3).textInputAutocapitalization(.sentences)
                                    .padding(VizSpacing.s12)
                                    .frame(minHeight: 44)
                                    .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.medium))
                                Button { selectedID = model.addText() } label: {
                                    Image(systemName: "plus").frame(width: 44, height: 44)
                                        .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.medium))
                                }.accessibilityLabel("Add another")
                            }
                            Picker("Edit text", selection: $selectedSection) {
                                Text("Font").tag(Section.look)
                                Text("Style").tag(Section.style)
                                Text("Animation").tag(Section.motion)
                                Text("Timing").tag(Section.timing)
                            }.pickerStyle(.segmented)
                            if selectedSection == .look { section("Font") {
                                Button { showFonts = true } label: {
                                    HStack {
                                        Image(systemName: "textformat")
                                        Text(FontLibrary.choice(for: layer.fontChoice).name)
                                        Spacer()
                                        Image(systemName: "chevron.right")
                                    }
                                }.buttonStyle(VizButtonStyles.SelectionRow())
                                HStack {
                                    Text("Size"); Slider(value: binding(\.fontSize, fallback: 72), in: 24...150)
                                    Text("\(Int(layer.fontSize))").monospacedDigit().frame(width: 36)
                                }
                                ColorPicker("Color", selection: colorBinding(\.color), supportsOpacity: false)
                                Picker("Alignment", selection: binding(\.alignment, fallback: .center)) {
                                    Text("Left").tag(TextLayer.Alignment.left)
                                    Text("Center").tag(TextLayer.Alignment.center)
                                    Text("Right").tag(TextLayer.Alignment.right)
                                }.pickerStyle(.segmented)
                                DisclosureGroup {
                                    slider("Opacity", key: \.opacity, value: layer.opacity, range: 0...1)
                                    slider("Letter spacing", key: \.letterSpacing, value: layer.letterSpacing, range: -4...12)
                                    slider("Line spacing", key: \.lineSpacing, value: layer.lineSpacing, range: 0...24)
                                } label: { Text("Fine tuning", tableName: "Viz28") }
                            } }
                            if selectedSection == .style { section("Style") {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: VizSpacing.s8) {
                                        ForEach([TextLayer.Effect.none, .outline, .shadow, .glow, .highlight, .neon], id: \.self) { effect in
                                            Button {
                                                edit { item in
                                                    item.effect = effect; item.strokeWidth = 0; item.shadow = false
                                                    item.backgroundOpacity = effect == .highlight ? 0.75 : 0
                                                }
                                            } label: {
                                                VStack(spacing: VizSpacing.s4) {
                                                    Text("Aa").font(.system(size: 22, weight: .semibold))
                                                    Text(LocalizedStringKey(effect == .highlight ? "Background" : effect.rawValue.capitalized)).font(VizTypography.caption)
                                                }.frame(width: 80, height: 64)
                                                    .background(layer.effect == effect ? VizColors.surfaceSelected : VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.small))
                                            }.buttonStyle(.plain)
                                        }
                                    }
                                }
                                if layer.effect == .outline || layer.effect == .neon { slider("Outline", key: \.strokeWidth, value: layer.strokeWidth, range: 0...12) }
                                if layer.effect == .highlight {
                                    ColorPicker("Background", selection: colorBinding(\.backgroundColor), supportsOpacity: false)
                                    slider("Background opacity", key: \.backgroundOpacity, value: layer.backgroundOpacity, range: 0...1)
                                    Toggle("Rounded background", isOn: binding(\.roundedBackground, fallback: true)).tint(VizColors.accent)
                                }
                                DisclosureGroup {
                                    slider("Outline", key: \.strokeWidth, value: layer.strokeWidth, range: 0...12)
                                    Toggle("Shadow", isOn: binding(\.shadow, fallback: false)).tint(VizColors.accent)
                                    ColorPicker("Background", selection: colorBinding(\.backgroundColor), supportsOpacity: false)
                                    slider("Background opacity", key: \.backgroundOpacity, value: layer.backgroundOpacity, range: 0...1)
                                    Toggle("Rounded background", isOn: binding(\.roundedBackground, fallback: true)).tint(VizColors.accent)
                                } label: { Text("Fine tuning", tableName: "Viz28") }
                            } }
                            if selectedSection == .motion { section("Animation") {
                                ScrollView(.horizontal, showsIndicators: false) {
                                    HStack(spacing: VizSpacing.s8) {
                                        ForEach([TextLayer.Animation.none, .fade, .slide, .zoom, .pop, .bounce, .typewriter], id: \.self) { animation in
                                            Button { edit { $0.animation = animation } } label: {
                                                VStack(spacing: VizSpacing.s4) {
                                                    Image(systemName: "textformat")
                                                    Text(LocalizedStringKey(animation.rawValue.capitalized)).font(VizTypography.caption)
                                                }.frame(width: 80, height: 64)
                                                    .background(layer.animation == animation ? VizColors.surfaceSelected : VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.small))
                                            }.buttonStyle(.plain)
                                        }
                                    }
                                }
                                if layer.animation != .none { slider("Animation length", key: \.animationDuration, value: layer.animationDuration, range: 0.1...1.5) }
                            } }
                            if selectedSection == .timing { section("Timing and position") {
                                Text("Adjust the text edges in Layers to change its timing.", tableName: "Viz28")
                                    .font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                                DisclosureGroup {
                                let bounds = model.project.mainTrack == nil ? model.project.trimStart...model.project.trimEnd : 0...model.project.playbackDuration
                                slider("Start", key: \.start, value: layer.start,
                                       range: bounds.lowerBound...max(bounds.lowerBound, min(bounds.upperBound, layer.end - 0.1)))
                                slider("End", key: \.end, value: layer.end,
                                       range: min(bounds.upperBound, max(bounds.lowerBound, layer.start + 0.1))...bounds.upperBound)
                                slider("Scale", key: \.scale, value: layer.scale, range: 0.5...2)
                                slider("Rotate", key: \.rotation, value: layer.rotation, range: -180...180)
                                } label: { Text("Fine tuning", tableName: "Viz28") }
                                Text("Drag, pinch or rotate the text on the video to position it.")
                                    .font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                            } }
                            HStack {
                                Button("Duplicate") {
                                    model.change { project in
                                        guard let item = project.textLayers.first(where: { $0.id == layer.id }) else { return }
                                        var copy = item; copy.id = UUID(); copy.centerY = min(0.95, item.centerY + 0.08)
                                        selectedID = copy.id; project.textLayers.append(copy)
                                    }
                                }.buttonStyle(VizButtonStyles.Secondary())
                                Button("Delete") {
                                    model.change { $0.textLayers.removeAll { $0.id == layer.id } }
                                    selectedID = model.project.textLayers.first?.id
                                }.buttonStyle(VizButtonStyles.Destructive())
                            }
                        }
                    }
                }.padding(VizSpacing.s16)
            }
            .scrollDismissesKeyboard(.interactively)
            .background(VizColors.backgroundPrimary)
            .foregroundStyle(VizColors.textPrimary)
            .navigationTitle("Text").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                EditingSheetActions(cancel: { model.finishSheetDraft(apply: false); dismiss() },
                                    apply: { model.finishSheetDraft(apply: true); dismiss() })
            }
            .sheet(isPresented: $showFonts) { fontPicker }
            .onAppear { model.beginSheetDraft(); if selectedID == nil { selectedID = model.project.textLayers.first?.id } }
        }
        .preferredColorScheme(.dark)
    }

    private var fontPicker: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: VizSpacing.s8) {
                    ForEach(FontLibrary.choices) { font in
                        Button {
                            edit { $0.fontChoice = font.id }
                            showFonts = false
                        } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: VizSpacing.s4) {
                                    Text(font.name).font(VizTypography.caption).foregroundStyle(VizColors.textSecondary)
                                    Text("Aa Ắ あ 한 中")
                                        .font(.custom(font.postScript, size: 23).weight(font.weight >= 700 ? .bold : font.weight >= 500 ? .medium : font.weight <= 300 ? .light : .regular))
                                }
                                Spacer()
                                if layer?.fontChoice == font.id { Image(systemName: "checkmark.circle.fill").foregroundStyle(VizColors.accent) }
                            }
                            .padding(VizSpacing.s16)
                            .background(VizColors.surfaceElevated, in: RoundedRectangle(cornerRadius: VizCorners.button))
                        }.buttonStyle(.plain)
                    }
                }.padding(VizSpacing.s16)
            }
            .background(VizColors.backgroundPrimary).foregroundStyle(VizColors.textPrimary)
            .navigationTitle("Fonts").navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button("Done") { showFonts = false } } }
        }.preferredColorScheme(.dark)
    }

    private func section<Content: View>(_ title: LocalizedStringKey, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: VizSpacing.s12) {
            content()
        }
    }
    private func slider(_ title: LocalizedStringKey, key: WritableKeyPath<TextLayer, Double>, value: Double,
                        range: ClosedRange<Double>) -> some View {
        HStack {
            Text(title).font(VizTypography.caption).frame(width: 95, alignment: .leading)
            Slider(value: binding(key, fallback: value), in: range)
            Text(String(format: "%.1f", value)).font(VizTypography.timecode).frame(width: 34)
        }
    }
    private func edit(_ update: (inout TextLayer) -> Void) {
        guard let selectedID else { return }
        model.change { project in
            guard let index = project.textLayers.firstIndex(where: { $0.id == selectedID }) else { return }
            update(&project.textLayers[index])
        }
    }
    private func binding<Value>(_ key: WritableKeyPath<TextLayer, Value>, fallback: Value) -> Binding<Value> {
        Binding(get: { layer?[keyPath: key] ?? fallback }, set: { value in edit { $0[keyPath: key] = value } })
    }
    private func colorBinding(_ key: WritableKeyPath<TextLayer, String>) -> Binding<Color> {
        Binding(get: { Color(hex: layer?[keyPath: key] ?? "#FFFFFF") },
                set: { color in edit { $0[keyPath: key] = color.hexRGB } })
    }
}

private extension Color {
    init(hex: String) {
        let raw = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let value = UInt64(raw, radix: 16) ?? 0xFFFFFF
        self.init(red: Double((value >> 16) & 255) / 255,
                  green: Double((value >> 8) & 255) / 255,
                  blue: Double(value & 255) / 255)
    }
    var hexRGB: String {
        let ui = UIColor(self)
        var red: CGFloat = 1, green: CGFloat = 1, blue: CGFloat = 1, alpha: CGFloat = 1
        ui.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "#%02X%02X%02X", Int(red * 255), Int(green * 255), Int(blue * 255))
    }
}
