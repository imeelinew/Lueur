import AppKit
import SwiftUI

struct CaptureOverlayView: View {
    let onComplete: (CGRect) -> Void
    let onCancel: () -> Void

    @State private var dragStart: CGPoint? = nil
    @State private var dragCurrent: CGPoint? = nil
    @State private var appeared = false

    private var selectionRect: CGRect? {
        guard let start = dragStart, let current = dragCurrent else { return nil }
        let x = min(start.x, current.x)
        let y = min(start.y, current.y)
        let w = abs(current.x - start.x)
        let h = abs(current.y - start.y)
        return CGRect(x: x, y: y, width: w, height: h)
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                // Subtle translucent veil with crystal-clear selection cutout
                Canvas { context, size in
                    let full = Path(CGRect(origin: .zero, size: size))
                    if let rect = selectionRect, rect.width > 4, rect.height > 4 {
                        var cutout = full
                        cutout.addRoundedRect(in: rect, cornerSize: CGSize(width: 12, height: 12))
                        context.fill(cutout, with: .color(.black.opacity(0.24)), style: FillStyle(eoFill: true))
                    } else {
                        context.fill(full, with: .color(.black.opacity(0.14)))
                    }
                }
                .allowsHitTesting(false)

                // Whisper-light Liquid Glass edge glow to silently signal capture mode
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(0.45),
                                Color.cyan.opacity(0.28),
                                Color.white.opacity(0.22),
                                Color.orange.opacity(0.24)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
                    .padding(3)
                    .opacity(appeared ? 1 : 0)
                    .allowsHitTesting(false)

                // Active selection marquee
                if let rect = selectionRect, rect.width > 4, rect.height > 4 {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(.white.opacity(0.92), lineWidth: 1.5)
                        .shadow(color: .white.opacity(0.45), radius: 8)
                        .frame(width: rect.width, height: rect.height)
                        .position(x: rect.midX, y: rect.midY)
                        .allowsHitTesting(false)

                    // Minimalist dimension pill
                    Text(LueurCopy.Format.pixelDimensions(width: Int(rect.width), height: Int(rect.height)))
                        .font(.system(size: 11, weight: .medium, design: .monospaced))
                        .foregroundStyle(.primary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .glassEffect(.regular, in: Capsule())
                        .position(
                            x: min(max(rect.maxX - 44, 60), proxy.size.width - 60),
                            y: min(rect.maxY + 20, proxy.size.height - 28)
                        )
                        .allowsHitTesting(false)
                }

                // Minimalist floating crosshair badge near top notch (no verbose instructions)
                VStack {
                    HStack(spacing: 8) {
                        Image(systemName: "viewfinder")
                            .font(.system(size: 13, weight: .semibold))
                        Text(LueurCopy.Capture.escapeBadge)
                            .font(.system(size: 11, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.top, 46)
                    Spacer()
                }
                .opacity(dragStart == nil ? (appeared ? 1 : 0) : 0)
                .animation(.easeOut(duration: 0.18), value: dragStart == nil)
                .allowsHitTesting(false)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .local)
                    .onChanged { value in
                        if dragStart == nil {
                            dragStart = value.startLocation
                        }
                        dragCurrent = value.location
                    }
                    .onEnded { value in
                        let start = dragStart ?? value.startLocation
                        let end = value.location
                        let rect = CGRect(
                            x: min(start.x, end.x),
                            y: min(start.y, end.y),
                            width: abs(end.x - start.x),
                            height: abs(end.y - start.y)
                        )
                        dragStart = nil
                        dragCurrent = nil

                        if rect.width >= 20 && rect.height >= 20 {
                            onComplete(rect)
                        } else {
                            // Single click without dragging cancels gracefully
                            onCancel()
                        }
                    }
            )
        }
        .onAppear {
            NSCursor.crosshair.push()
            withAnimation(.easeOut(duration: 0.22)) {
                appeared = true
            }
        }
        .onDisappear {
            NSCursor.pop()
        }
    }
}
