import SwiftUI
import PhotosUI

// MARK: - The two choices the user makes

enum GarmentType: String, CaseIterable {
    case tshirt = "T-Shirt"
    case jeans = "Jeans"
    case sweater = "Sweater"
}

enum TargetStyle: String, CaseIterable {
    case cropTop = "Crop Top"
    case toteBag = "Tote Bag"
    case shorts = "Shorts"
    case headband = "Headband"
}

// MARK: - One line drawn on top of the photo
// x1/y1/x2/y2 are fractions from 0 to 1, so 0.5 always means
// "the middle of the photo" no matter what size the photo is.

struct CutLine: Identifiable {
    let id = UUID()
    let x1: CGFloat
    let y1: CGFloat
    let x2: CGFloat
    let y2: CGFloat
    let color: Color
    let dashed: Bool
    let label: String
}

// MARK: - The main screen

struct ContentView: View {
    @State private var selectedItem: PhotosPickerItem?
    @State private var uiImage: UIImage?
    @State private var garment: GarmentType = .tshirt
    @State private var target: TargetStyle = .cropTop

    // Every photo gets shown at this exact size, so we never have to
    // do any math to figure out where things landed.
    let photoWidth: CGFloat = 300
    let photoHeight: CGFloat = 380

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Recut")
                    .font(.largeTitle.bold())

                PhotosPicker(selection: $selectedItem, matching: .images) {
                    photoWithMarkup
                }
                .onChange(of: selectedItem) { _, newItem in
                    Task { @MainActor in
                        if let newItem,
                           let data = try? await newItem.loadTransferable(type: Data.self),
                           let image = UIImage(data: data) {
                            uiImage = image
                        }
                    }
                }

                Picker("Garment", selection: $garment) {
                    ForEach(GarmentType.allCases, id: \.self) { g in
                        Text(g.rawValue).tag(g)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)

                Picker("Turn into", selection: $target) {
                    ForEach(TargetStyle.allCases, id: \.self) { t in
                        Text(t.rawValue).tag(t)
                    }
                }
                .pickerStyle(.menu)

                legend

                Text(summary(for: garment, target: target))
                    .font(.footnote)
                    .foregroundColor(.gray)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)
            }
            .padding(.vertical)
        }
    }

    // The photo (or a placeholder), with the cut lines drawn on top
    var photoWithMarkup: some View {
        ZStack {
            if let uiImage {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFill()
                    .frame(width: photoWidth, height: photoHeight)
                    .clipped()
            } else {
                Rectangle()
                    .fill(Color(.systemGray5))
                    .frame(width: photoWidth, height: photoHeight)
                Text("Tap to choose a photo")
                    .foregroundColor(.gray)
            }

            ForEach(lines(for: garment, target: target)) { line in
                Path { path in
                    path.move(to: CGPoint(x: line.x1 * photoWidth, y: line.y1 * photoHeight))
                    path.addLine(to: CGPoint(x: line.x2 * photoWidth, y: line.y2 * photoHeight))
                }
                .stroke(line.color, style: StrokeStyle(lineWidth: 3, dash: line.dashed ? [6, 4] : []))

                Text(line.label)
                    .font(.caption2.bold())
                    .foregroundColor(.white)
                    .padding(4)
                    .background(Color.black.opacity(0.6))
                    .cornerRadius(4)
                    .position(
                        x: (line.x1 + line.x2) / 2 * photoWidth,
                        y: (line.y1 + line.y2) / 2 * photoHeight - 14
                    )
            }
        }
        .frame(width: photoWidth, height: photoHeight)
        .cornerRadius(16)
    }

    var legend: some View {
        HStack(spacing: 16) {
            Label("Cut", systemImage: "circle.fill").foregroundColor(.red)
            Label("Fold", systemImage: "circle.fill").foregroundColor(.blue)
            Label("Keep", systemImage: "circle.fill").foregroundColor(.green)
        }
        .font(.caption)
    }

    // MARK: - The "brain" of the app: which lines to draw for a given combo.
    // This is just a big switch statement — no database, no AI, no image
    // analysis. Add a new `case` here any time you want to support a new combo.

    func lines(for garment: GarmentType, target: TargetStyle) -> [CutLine] {
        switch (garment, target) {

        case (.tshirt, .cropTop):
            return [
                CutLine(x1: 0.1, y1: 0.55, x2: 0.9, y2: 0.55, color: .red, dashed: false, label: "Cut here"),
                CutLine(x1: 0.1, y1: 0.92, x2: 0.9, y2: 0.92, color: .green, dashed: true, label: "Keep as waistband")
            ]

        case (.tshirt, .toteBag):
            return [
                CutLine(x1: 0.05, y1: 0.25, x2: 0.25, y2: 0.15, color: .red, dashed: false, label: "Cut sleeve"),
                CutLine(x1: 0.95, y1: 0.25, x2: 0.75, y2: 0.15, color: .red, dashed: false, label: "Cut sleeve"),
                CutLine(x1: 0.1, y1: 0.95, x2: 0.9, y2: 0.95, color: .blue, dashed: true, label: "Sew shut")
            ]

        case (.jeans, .shorts):
            return [
                CutLine(x1: 0.1, y1: 0.48, x2: 0.45, y2: 0.46, color: .red, dashed: false, label: "Cut here"),
                CutLine(x1: 0.55, y1: 0.46, x2: 0.9, y2: 0.48, color: .red, dashed: false, label: "Cut here")
            ]

        case (.sweater, .headband):
            return [
                CutLine(x1: 0.05, y1: 0.3, x2: 0.05, y2: 0.45, color: .red, dashed: false, label: "Cut strip"),
                CutLine(x1: 0.25, y1: 0.3, x2: 0.25, y2: 0.45, color: .red, dashed: false, label: "Cut strip")
            ]

        default:
            // No hand-made guide for this combo yet — show a generic starting cut.
            return [
                CutLine(x1: 0.5, y1: 0.05, x2: 0.5, y2: 0.95, color: .blue, dashed: true, label: "Fold"),
                CutLine(x1: 0.15, y1: 0.5, x2: 0.85, y2: 0.5, color: .red, dashed: false, label: "Rough cut")
            ]
        }
    }

    func summary(for garment: GarmentType, target: TargetStyle) -> String {
        switch (garment, target) {
        case (.tshirt, .cropTop):
            return "One straight cut below the ribcage. Keep the hem as your new waistband."
        case (.tshirt, .toteBag):
            return "Cut off the sleeves, then sew the bottom hem shut."
        case (.jeans, .shorts):
            return "Cut both legs just below the crotch seam. Fray or hem the edges."
        case (.sweater, .headband):
            return "Cut a wide strip from the sleeve and sew it into a loop."
        default:
            return "No exact guide yet for this combo — here's a rough starting cut."
        }
    }
}

#Preview {
    ContentView()
}
