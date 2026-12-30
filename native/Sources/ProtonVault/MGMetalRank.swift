import SwiftUI

struct MGMetalRank: View {
    let value: String?
    @Environment(\.colorScheme) private var scheme
    private var index: Int? {
        let key = value?.uppercased().replacingOccurrences(of:" ",with:"_")
        return ["EXCELLENT","VERY_GOOD","GOOD","PLAYABLE","BARELY_PLAYABLE","UNPLAYABLE"].firstIndex { $0 == key }
    }
    private let names = ["Excellent","Very Good","Good","Playable","Barely Playable","Unplayable"]
    private let numerals = ["V","IV","III","II","I","0"]
    private let palettes: [[UInt32]] = [[0xfff0b2,0xdfb44e,0x987024,0x352d20],[0xb4ffe1,0x53c99b,0x287a60,0x20372f],[0xc4e7ff,0x6faee7,0x365e9b,0x243449],[0xe8edf7,0xa4b3c9,0x63758e,0x303b4b],[0xf7cfad,0xc48a5c,0x855037,0x3b302b],[0xf5b2b9,0xb95d70,0x76394c,0x3d2935]]
    private func color(_ v:UInt32) -> Color {
        Color(red:Double((v>>16)&255)/255,green:Double((v>>8)&255)/255,blue:Double(v&255)/255)
    }
    var body: some View {
        if let i = index {
            let c = palettes[i].map(color)
            HStack(spacing:8) {
                Canvas { ctx,size in
                    let k = min(size.width,size.height)/64
                    func point(_ x:CGFloat,_ y:CGFloat)->CGPoint { CGPoint(x:x*k,y:y*k) }
                    func shape(_ coords:[(CGFloat,CGFloat)],_ fill:GraphicsContext.Shading,_ stroke:Color? = nil) {
                        var p = Path()
                        guard let first = coords.first else { return }
                        p.move(to:point(first.0,first.1))
                        for v in coords.dropFirst() { p.addLine(to:point(v.0,v.1)) }
                        p.closeSubpath()
                        ctx.fill(p,with:fill)
                        if let stroke { ctx.stroke(p,with:.color(stroke),style:StrokeStyle(lineWidth:0.8*k,lineJoin:.round)) }
                    }
                    let metal = GraphicsContext.Shading.linearGradient(Gradient(stops:[.init(color:c[0],location:0),.init(color:c[1],location:0.42),.init(color:c[1],location:0.65),.init(color:c[2],location:1)]),startPoint:point(0,0),endPoint:point(64,64))
                    if i < 2 {
                        shape([(19,24),(3,17),(8,29),(16,32),(9,32),(19,43)],metal,c[1])
                        shape([(45,24),(61,17),(56,29),(48,32),(55,32),(45,43)],metal,c[1])
                    }
                    if i == 0 { shape([(21,13),(19,3),(27,8),(32,1),(37,8),(45,3),(43,13)],metal,c[0]) }
                    shape([(32,9),(49,19),(49,41),(32,54),(15,41),(15,19)],.color(c[2]),c[0])
                    shape([(32,13),(45,21),(45,39),(32,49),(19,39),(19,21)],metal,c[1])
                    shape([(32,13),(19,21),(19,39),(22,37),(22,23)],.color(c[0].opacity(0.55)))
                    shape([(45,21),(45,39),(32,49),(32,45),(42,37),(42,23)],.color(c[2].opacity(0.6)))
                    ctx.draw(Text(numerals[i]).font(.system(size:18*k,weight:.bold)).foregroundColor(c[0].opacity(0.7)),at:point(32,31))
                    ctx.draw(Text(numerals[i]).font(.system(size:18*k,weight:.bold)).foregroundColor(c[3]),at:point(32,30))
                    for n in 0..<(5-i) {
                        let x = 32+(CGFloat(n)-CGFloat(4-i)/2)*5
                        ctx.fill(Path(ellipseIn:CGRect(x:(x-1.5)*k,y:57.5*k,width:3*k,height:3*k)),with:.color(c[1]))
                    }
                }.frame(width:48,height:48).padding(2).background(c[3],in:RoundedRectangle(cornerRadius:10)).accessibilityHidden(true)
                VStack(alignment:.leading,spacing:3) {
                    Text(names[i]).font(.subheadline.weight(.semibold)).foregroundStyle(scheme == .dark ? c[0] : c[2])
                    Text("Compatibility").font(.caption2).foregroundStyle(.secondary)
                }
            }.accessibilityElement(children:.combine)
        } else {
            Label(value?.replacingOccurrences(of:"_",with:" ").capitalized ?? "Not reported",systemImage:"questionmark.circle").font(.caption).foregroundStyle(.secondary)
        }
    }
}
