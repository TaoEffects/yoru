import SwiftUI

/// The compact version of Yoru 04. Render directly at the display scale.
struct YoruMark: View {
  let dark: Bool

  var body: some View {
    Canvas { context, size in
      let side = min(size.width, size.height)
      context.translateBy(x: (size.width - side) / 2, y: (size.height - side) / 2)
      context.scaleBy(x: side / 374, y: side / 374)
      context.translateBy(x: -87, y: -149)
      let wine = Color(red: 0.34, green: 0.02, blue: 0.14)
      let cream = Color(red: 1, green: 0.93, blue: 0.86)
      let blush = Color(red: 1, green: 0.48, blue: 0.64)
      let raspberry = Color(red: 0.81, green: 0.09, blue: 0.34)
      let moon = GraphicsContext.Shading.linearGradient(
        Gradient(colors: [blush, raspberry]), startPoint: CGPoint(x: 150, y: 160),
        endPoint: CGPoint(x: 210, y: 510))
      context.fill(Self.moon, with: dark ? moon : .color(wine))
      context.fill(Self.cat, with: .color(dark ? cream : wine))
      context.fill(Self.ears, with: .color(blush))
      context.fill(Self.eyes, with: .color(dark ? wine : cream))
      context.fill(Self.stripe, with: .color(dark ? wine : cream))
      context.fill(
        Self.tailshape,
        with: .linearGradient(
          Gradient(colors: [blush, raspberry]), startPoint: CGPoint(x: 235, y: 398),
          endPoint: CGPoint(x: 276, y: 520)))
      context.fill(Self.star, with: .color(dark ? blush : wine))
    }
    .accessibilityHidden(true)
  }

  private static let moon = Path { p in
    p.move(to: CGPoint(x: 284, y: 155))
    p.addCurve(
      to: CGPoint(x: 94, y: 329), control1: CGPoint(x: 181, y: 161),
      control2: CGPoint(x: 97, y: 231))
    p.addCurve(
      to: CGPoint(x: 278, y: 517), control1: CGPoint(x: 90, y: 433),
      control2: CGPoint(x: 174, y: 518))
    p.addCurve(
      to: CGPoint(x: 453, y: 389), control1: CGPoint(x: 375, y: 517),
      control2: CGPoint(x: 452, y: 458))
    p.addCurve(
      to: CGPoint(x: 215, y: 405), control1: CGPoint(x: 397, y: 486),
      control2: CGPoint(x: 282, y: 464))
    p.addCurve(
      to: CGPoint(x: 284, y: 155), control1: CGPoint(x: 132, y: 333),
      control2: CGPoint(x: 159, y: 192))
    p.closeSubpath()
  }
  private static let cat = Path { p in
    p.move(to: CGPoint(x: 139, y: 427))
    p.addCurve(
      to: CGPoint(x: 186, y: 380), control1: CGPoint(x: 128, y: 400),
      control2: CGPoint(x: 150, y: 371))
    p.addQuadCurve(to: CGPoint(x: 191, y: 364), control: CGPoint(x: 185, y: 373))
    p.addQuadCurve(to: CGPoint(x: 176, y: 305), control: CGPoint(x: 174, y: 338))
    p.addQuadCurve(to: CGPoint(x: 231, y: 320), control: CGPoint(x: 201, y: 303))
    p.addQuadCurve(to: CGPoint(x: 253, y: 309), control: CGPoint(x: 240, y: 313))
    p.addQuadCurve(to: CGPoint(x: 256, y: 248), control: CGPoint(x: 247, y: 281))
    p.addQuadCurve(to: CGPoint(x: 322, y: 288), control: CGPoint(x: 283, y: 254))
    p.addCurve(
      to: CGPoint(x: 453, y: 389), control1: CGPoint(x: 395, y: 280),
      control2: CGPoint(x: 450, y: 330))
    p.addCurve(
      to: CGPoint(x: 330, y: 483), control1: CGPoint(x: 453, y: 437),
      control2: CGPoint(x: 402, y: 481))
    p.addCurve(
      to: CGPoint(x: 139, y: 427), control1: CGPoint(x: 257, y: 484),
      control2: CGPoint(x: 194, y: 463))
    p.closeSubpath()
  }
  private static let tailshape = Path { p in
    p.move(to: CGPoint(x: 145, y: 440))
    p.addCurve(
      to: CGPoint(x: 198, y: 411), control1: CGPoint(x: 138, y: 417),
      control2: CGPoint(x: 164, y: 398))
    p.addCurve(
      to: CGPoint(x: 453, y: 389), control1: CGPoint(x: 270, y: 441),
      control2: CGPoint(x: 382, y: 523))
    p.addCurve(
      to: CGPoint(x: 274, y: 517), control1: CGPoint(x: 450, y: 463),
      control2: CGPoint(x: 372, y: 519))
    p.addCurve(
      to: CGPoint(x: 145, y: 440), control1: CGPoint(x: 217, y: 516),
      control2: CGPoint(x: 161, y: 476))
    p.closeSubpath()
  }
  private static let stripe = Path { p in
    p.move(to: CGPoint(x: 225, y: 424))
    p.addCurve(
      to: CGPoint(x: 389, y: 384), control1: CGPoint(x: 260, y: 435),
      control2: CGPoint(x: 272, y: 372))
    p.addCurve(
      to: CGPoint(x: 248, y: 411), control1: CGPoint(x: 317, y: 370),
      control2: CGPoint(x: 286, y: 393))
    p.addQuadCurve(to: CGPoint(x: 215, y: 417), control: CGPoint(x: 236, y: 417))
    p.closeSubpath()
  }
  private static let eyes = Path { p in
    p.move(to: CGPoint(x: 209, y: 390))
    p.addQuadCurve(to: CGPoint(x: 248, y: 378), control: CGPoint(x: 228, y: 396))
    p.addCurve(
      to: CGPoint(x: 209, y: 390), control1: CGPoint(x: 246, y: 403),
      control2: CGPoint(x: 219, y: 407))
    p.move(to: CGPoint(x: 273, y: 366))
    p.addQuadCurve(to: CGPoint(x: 303, y: 334), control: CGPoint(x: 295, y: 357))
    p.addCurve(
      to: CGPoint(x: 273, y: 366), control1: CGPoint(x: 313, y: 352),
      control2: CGPoint(x: 297, y: 377))
  }
  private static let ears = Path { p in
    p.move(to: CGPoint(x: 183, y: 312))
    p.addQuadCurve(to: CGPoint(x: 215, y: 327), control: CGPoint(x: 200, y: 315))
    p.addLine(to: CGPoint(x: 197, y: 350))
    p.addQuadCurve(to: CGPoint(x: 183, y: 312), control: CGPoint(x: 186, y: 332))
    p.move(to: CGPoint(x: 265, y: 261))
    p.addQuadCurve(to: CGPoint(x: 301, y: 290), control: CGPoint(x: 286, y: 270))
    p.addQuadCurve(to: CGPoint(x: 262, y: 301), control: CGPoint(x: 276, y: 293))
    p.addQuadCurve(to: CGPoint(x: 265, y: 261), control: CGPoint(x: 259, y: 279))
  }
  private static let star = Path { p in
    p.move(to: CGPoint(x: 354, y: 176))
    p.addCurve(
      to: CGPoint(x: 392, y: 214), control1: CGPoint(x: 359, y: 202),
      control2: CGPoint(x: 365, y: 209))
    p.addQuadCurve(to: CGPoint(x: 354, y: 252), control: CGPoint(x: 359, y: 219))
    p.addQuadCurve(to: CGPoint(x: 316, y: 214), control: CGPoint(x: 349, y: 219))
    p.addCurve(
      to: CGPoint(x: 354, y: 176), control1: CGPoint(x: 344, y: 209),
      control2: CGPoint(x: 349, y: 202))
    p.closeSubpath()
  }
}
