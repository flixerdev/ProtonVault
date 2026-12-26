import SwiftUI

struct VaultLoadingView: View {
    var title: String
    var message: String
    var cancel: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var epoch = Date()

    private static let logoPaths: [Path] = {
        func make(_ build: (inout Path) -> Void) -> Path { var p = Path(); build(&p); p.closeSubpath(); return p }
        return [
            make { p in
                func m(_ x:CGFloat,_ y:CGFloat){p.move(to:CGPoint(x:x,y:y))}
                func l(_ x:CGFloat,_ y:CGFloat){p.addLine(to:CGPoint(x:x,y:y))}
                func q(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat){p.addQuadCurve(to:CGPoint(x:a,y:b),control:CGPoint(x:x,y:y))}
                m(410,20);l(10,220);l(190,320);l(445,205);q(466,196,488,203);l(707,315);q(744,335,744,381);l(744,418);q(744,446,716,463);l(426,608);l(385,745);l(440,786);q(458,796,482,781);l(850,598);q(944,546,944,447);l(944,352);q(944,275,845,190);l(548,28);q(478,-10,410,20)
            },
            make { p in
                func m(_ x:CGFloat,_ y:CGFloat){p.move(to:CGPoint(x:x,y:y))}
                func l(_ x:CGFloat,_ y:CGFloat){p.addLine(to:CGPoint(x:x,y:y))}
                func q(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat){p.addQuadCurve(to:CGPoint(x:a,y:b),control:CGPoint(x:x,y:y))}
                m(620,390);l(465,310);q(451,302,430,314);l(170,443);q(140,460,120,520);l(-12,985);l(229,873);l(328,556);q(335,538,360,523);l(620,398)
            }
        ]
    }()

    var body: some View {
        VStack(spacing: 14) {
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: reduceMotion)) { timeline in
                Canvas { context, size in
                    let t = reduceMotion ? 0.6 : max(0, timeline.date.timeIntervalSince(epoch)).truncatingRemainder(dividingBy:4) / 4
                    func ease(_ x: Double) -> Double { let v = min(1,max(0,x)); return v*v*(3-2*v) }
                    let fill = ease((t-0.22)/0.26) * (1-ease((t-0.72)/0.28))
                    let trace = ease(t/0.42)
                    let erase = ease((t-0.60)/0.30)
                    let alpha = (1-0.7*ease((t-0.42)/0.18)) * (1-ease((t-0.60)/0.30))
                    let scale = min(size.width,size.height)/1240
                    let transform = CGAffineTransform(a:scale,b:0,c:0,d:scale,tx:size.width/2-470*scale,ty:size.height/2-500*scale)
                    for original in Self.logoPaths {
                        let path = original.applying(transform)
                        context.fill(path,with:.color(Color.blue.opacity(0.10)))
                        context.stroke(path,with:.color(Color.secondary.opacity(0.20)),lineWidth:0.6)
                        var solid = context
                        solid.opacity = fill
                        solid.fill(path,with:.linearGradient(Gradient(colors:[Color(red:0.33,green:0.75,blue:1),Color(red:0.03,green:0.48,blue:1)]),startPoint:.zero,endPoint:CGPoint(x:size.width,y:size.height)))
                        if !reduceMotion && trace > erase {
                            let line = path.trimmedPath(from:erase,to:trace)
                            var glow = context
                            glow.opacity = alpha*0.28
                            glow.addFilter(.blur(radius:1.4))
                            glow.stroke(line,with:.color(.blue),style:StrokeStyle(lineWidth:2.5,lineCap:.round,lineJoin:.round))
                            var edge = context
                            edge.opacity = alpha
                            edge.stroke(line,with:.color(Color(red:0.51,green:0.79,blue:1)),style:StrokeStyle(lineWidth:1.2,lineCap:.round,lineJoin:.round))
                        }
                    }
                }
            }.frame(width:132,height:132).accessibilityHidden(true)
            Text(title).font(.title2.weight(.semibold))
            Text(message).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
            if let cancel { Button("Cancel", action:cancel).buttonStyle(VaultActionStyle()) }
        }.padding(32).frame(maxWidth:440)
    }
}

/// Keep the overlay mounted so opacity and geometry animate even when auth state
/// changes outside a SwiftUI animation transaction.
struct VaultLoadingOverlay: View {
    let active: Bool
    let title: String
    let message: String
    var cancel: (() -> Void)? = nil
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var revealed = false
    @State private var mounted = false

    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial).opacity(revealed ? 1 : 0)
            if mounted {
                VaultLoadingView(title:title, message:message, cancel:cancel)
                    .opacity(revealed ? 1 : 0)
                    .scaleEffect(reduceMotion || revealed ? 1 : 0.94)
                    .offset(y: reduceMotion || revealed ? 0 : 12)
            }
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .allowsHitTesting(active)
        .accessibilityHidden(!active)
        .task(id:active) {
            if active {
                mounted = true
                await Task.yield()
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration:reduceMotion ? 0.12 : 0.38)) { revealed = true }
            } else {
                withAnimation(.easeInOut(duration:reduceMotion ? 0.12 : 0.28)) { revealed = false }
                try? await Task.sleep(for:.milliseconds(300))
                guard !Task.isCancelled else { return }
                mounted = false
            }
        }
    }
}
