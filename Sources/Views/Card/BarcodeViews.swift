import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Core Image work for the card: the QR code.
enum BarcodeImages {
    private static let context = CIContext()

    /// The QR the desk scanner reads first: black on white, error correction
    /// M (rides out glare and a scratched screen), with a quiet zone of at
    /// least 4 modules added around Core Image's output. One pixel per module;
    /// the view scales it up with no smoothing.
    static func qr(_ text: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let code = filter.outputImage else { return nil }
        let framed = code.composited(over: CIImage(color: .white)
            .cropped(to: code.extent.insetBy(dx: -4, dy: -4)))
        return context.createCGImage(framed, from: framed.extent)
    }
}

struct QRCodeView: View {
    let text: String

    var body: some View {
        if let image = BarcodeImages.qr(text) {
            Image(decorative: image, scale: 1)
                .interpolation(.none)
                .resizable()
                .scaledToFit()
                .accessibilityHidden(true)
        }
    }
}

/// The Code 128 symbol, drawn module by module from `Code128.encode`: dark
/// bars on the light panel, a 10-module quiet zone each side, and every
/// module snapped to whole device pixels so the bar widths stay exact.
struct Code128View: View {
    let text: String
    var barColor: Color = Theme.ink

    @Environment(\.displayScale) var displayScale

    var body: some View {
        if let symbol = Code128.encode(text) {
            Canvas { context, size in
                let quiet = 10
                let total = CGFloat(symbol.moduleCount + quiet * 2)
                let pixels = max(1, (size.width * displayScale / total).rounded(.down))
                let module = pixels / displayScale
                let left = ((size.width - module * total) / 2).rounded(.down) + module * CGFloat(quiet)
                for bar in symbol.bars {
                    let rect = CGRect(x: left + CGFloat(bar.lowerBound) * module,
                                      y: 0,
                                      width: CGFloat(bar.count) * module,
                                      height: size.height)
                    context.fill(Path(rect), with: .color(barColor))
                }
            }
            .accessibilityHidden(true)
        }
    }
}
