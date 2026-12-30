import SwiftUI

extension Color {
    private init(sanctuary rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }

    static let ivory = Color(sanctuary: 0xFCFAF5)
    static let dawn = Color(sanctuary: 0xF6E8C7)
    static let champagne = Color(sanctuary: 0xD7B66B)
    static let giltLine = Color(sanctuary: 0xDFCEA7)
    static let antiqueGold = Color(sanctuary: 0x79591E)
    static let prayerInk = Color(sanctuary: 0x302A21)
    static let mutedInk = Color(sanctuary: 0x706656)
    static let warningInk = Color(sanctuary: 0x993B35)
}

extension LinearGradient {
    static var prayerGold: LinearGradient {
        LinearGradient(colors: [.dawn, .champagne], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

extension View {
    func crystal(radius: CGFloat = 24) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return background(Color.white, in: shape)
            .shadow(color: Color.antiqueGold.opacity(0.10), radius: 15, y: 7)
    }

    func editorial(_ size: CGFloat = 29) -> some View {
        font(.system(size: size,weight: .medium,design: .serif)).fixedSize(horizontal: false,vertical: true)
    }
    func eyebrow() -> some View {
        font(.caption2.bold()).tracking(2).textCase(.uppercase).foregroundStyle(Color.antiqueGold)
    }
}

struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(Color.prayerInk)
            .frame(maxWidth: .infinity,minHeight: 52)
            .goldSurface()
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct SoftButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.medium)).padding(.horizontal,13).frame(minHeight: 44)
            .foregroundStyle(configuration.role == .destructive ? Color.warningInk : .antiqueGold)
            .prayerGlass()
    }
}

struct BreathLight: View {
    let expanded: Bool
    var body: some View {
        ZStack {
            ForEach(0..<2) { i in
                Circle().stroke(Color.antiqueGold.opacity(0.75 - Double(i)*0.15),lineWidth: 1)
                    .padding(CGFloat(i)*9)
            }
            Image(systemName: "flame").font(.title).foregroundStyle(Color.antiqueGold)
        }
        .background(RadialGradient(colors: [.dawn,.clear],center: .center,startRadius: 0,endRadius: 72))
        .frame(width: 136,height: 136)
        .scaleEffect(expanded ? 1 : 0.62).animation(.easeInOut(duration: 4),value: expanded)
    }
}

extension Mood {
    var icon: String {
        switch self {
        case .anxiety: return "wind"
        case .sleep: return "moon.stars"
        case .relationships: return "person.2"
        case .gratitude: return "sun.max"
        case .silence: return "leaf"
        }
    }
    var topics: [String] {
        switch self {
        case .anxiety: return ["Interview","Money","Health","Uncertainty"]
        case .sleep: return ["Racing thoughts","Waking up","Loneliness"]
        case .relationships: return ["Family","Conflict","Forgiveness"]
        case .gratitude: return ["Kindness","Family","Answered prayer"]
        case .silence: return ["Grief","Exhaustion","Anger"]
        }
    }
}

struct PrayerToolbarStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.medium))
            .padding(.horizontal,14).frame(minWidth:44,minHeight:44)
            .foregroundStyle(Color.antiqueGold).prayerGlass().scaleEffect(configuration.isPressed ? 0.94 : 1)
    }
}

extension View {
    func prayerGroup() -> some View {
        frame(maxWidth:.infinity,alignment:.leading).padding(18)
            .crystal(radius: 20)
    }
}

struct JourneyNode: View {
    let day: Int
    let symbol: String
    var extensionLength: CGFloat = 7
    var body: some View {
        Image(systemName:symbol)
            .foregroundStyle(Color.antiqueGold)
            .frame(width:26).frame(maxHeight:.infinity)
            .background {
                GeometryReader { bounds in
                    let mid = bounds.size.height / 2
                    Path { path in
                        if day > 1 {
                            path.move(to:CGPoint(x:13,y:-extensionLength))
                            path.addLine(to:CGPoint(x:13,y:mid - 11))
                        }
                        if day < 7 {
                            path.move(to:CGPoint(x:13,y:mid + 11))
                            path.addLine(to:CGPoint(x:13,y:bounds.size.height + extensionLength))
                        }
                    }.stroke(Color.giltLine,lineWidth:1)
                }
            }
    }
}

struct SanctuaryLight: View {
    var body: some View {
        GeometryReader { frame in
            let radius = min(frame.size.width * 0.31,frame.size.height * 0.16)
            ZStack {
                RadialGradient(colors:[Color.white,Color.dawn.opacity(0.78),.clear],center:.center,startRadius:1,endRadius:radius*1.56)
                Canvas { context, size in
                    let center = CGPoint(x:size.width/2,y:size.height/2)
                    context.translateBy(x:center.x,y:center.y)
                    for i in 0..<48 {
                        var ray = Path()
                        ray.move(to:CGPoint(x:0,y:radius*0.62))
                        ray.addLine(to:CGPoint(x:0,y:radius*(i.isMultiple(of:4) ? 1.12 : 0.89)))
                        context.stroke(ray,with:.color(.antiqueGold.opacity(0.48)),lineWidth:0.75)
                        context.rotate(by:.degrees(7.5))
                    }
                }
                Path { path in
                    let mid = CGPoint(x: frame.size.width / 2, y: frame.size.height * 0.36)
                    path.addArc(center: mid, radius: radius * 1.2, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false)
                    path.addLine(to: CGPoint(x: mid.x + radius * 1.2, y: mid.y + radius))
                    path.move(to: CGPoint(x: mid.x - radius * 1.2, y: mid.y))
                    path.addLine(to: CGPoint(x: mid.x - radius * 1.2, y: mid.y + radius))
                }.stroke(LinearGradient(colors: [.champagne, .clear], startPoint: .top, endPoint: .bottom), lineWidth: 1)
                PrayerMark(diameter: radius * 0.8)
            }.frame(width:frame.size.width,height:frame.size.height*0.72)
        }.allowsHitTesting(false)
    }
}

extension View {
    @ViewBuilder func prayerGlass() -> some View {
        if #available(iOS 26.0, *) {
            glassEffect(.regular.interactive(), in: Capsule())
        } else {
            background(.regularMaterial, in: Capsule())
                .shadow(color: Color.antiqueGold.opacity(0.13), radius: 8, y: 4)
        }
    }

    func goldSurface() -> some View {
        background {
            Capsule().fill(LinearGradient.prayerGold)
                .shadow(color: Color.antiqueGold.opacity(0.22), radius: 8, y: 5)
        }
    }
}

struct StoryQuill: View {
    var body: some View {
        Canvas { ctx, size in
            ctx.scaleBy(x:size.width/24,y:size.height/24)
            var pen = Path()
            pen.move(to:CGPoint(x:5,y:18))
            pen.addCurve(to:CGPoint(x:21,y:2),control1:CGPoint(x:4,y:9),control2:CGPoint(x:12,y:3))
            pen.addQuadCurve(to:CGPoint(x:18,y:12),control:CGPoint(x:21,y:8))
            pen.addLine(to:CGPoint(x:14,y:13))
            pen.addLine(to:CGPoint(x:16,y:14))
            pen.addQuadCurve(to:CGPoint(x:5,y:18),control:CGPoint(x:12,y:19))
            pen.move(to:CGPoint(x:2,y:22))
            pen.addQuadCurve(to:CGPoint(x:15,y:8),control:CGPoint(x:8,y:14))
            ctx.stroke(pen,with:.foreground,style:StrokeStyle(lineWidth:1.55,lineCap:.round,lineJoin:.round))
        }.accessibilityHidden(true)
    }
}

struct SurfaceSearch: View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var travel = false
    var body: some View {
        ZStack {
            Image(systemName:"viewfinder")
                .font(.system(size:96,weight:.light))
                .foregroundStyle(Color.white).shadow(color:Color.prayerInk,radius:2)
            Capsule().fill(LinearGradient(colors:[.clear,.cyan,.white,.cyan,.clear],startPoint:.leading,endPoint:.trailing))
                .frame(width:94,height:2).shadow(color:.cyan,radius:6)
                .offset(y:reduced ? 0 : travel ? 36 : -36)
        }
        .onAppear {
            if !reduced { withAnimation(.easeInOut(duration:1.8).repeatForever()) { travel = true } }
        }.allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct PrayerMark: View {
    var diameter: CGFloat = 24
    var body: some View {
        Canvas { ctx, size in
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x: diameter / 24, y: diameter / 24)
            let ink = GraphicsContext.Shading.color(.antiqueGold)
            var halo = Path()
            halo.addArc(center: CGPoint(x:0,y:-1), radius:9.5, startAngle:.degrees(115), endAngle:.degrees(425), clockwise:false)
            ctx.stroke(halo,with:ink,style:StrokeStyle(lineWidth:diameter > 40 ? 0.65 : 1.25,lineCap:.round))
            var cross = Path()
            cross.move(to:CGPoint(x:0,y:-6))
            cross.addLine(to:CGPoint(x:0,y:11))
            cross.move(to:CGPoint(x:-4.5,y:-1.5))
            cross.addLine(to:CGPoint(x:4.5,y:-1.5))
            ctx.stroke(cross,with:ink,style:StrokeStyle(lineWidth:diameter > 40 ? 1 : 1.55,lineCap:.round))
        }.frame(width:diameter,height:diameter)
    }
}

struct ListeningMist: View {
    let listening: Bool
    let speech: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        TimelineView(.animation(minimumInterval:1.0/24,paused:reduced || !listening)) { frame in
            Canvas { context,size in
                let t = reduced ? 0 : frame.date.timeIntervalSinceReferenceDate
                context.addFilter(.blur(radius:15))
                for i in 0..<5 {
                    let j = Double(i)
                    let phase = t * (0.8 + j*0.13) + j*1.6
                    let x = size.width * (0.5 + 0.30 * sin(phase))
                    let y = size.height * (0.70 + 0.16 * cos(phase*1.4))
                    let h = (speech ? 40.0 : 25.0) + 12 * sin(phase*1.8)
                    let rect = CGRect(x:x-size.width*0.30,y:y-h/2,width:size.width*0.6,height:h)
                    let tint:Color = i.isMultiple(of:2) ? .champagne : .dawn
                    context.fill(Path(ellipseIn:rect),with:.color(tint.opacity(0.28)))
                }
            }
        }.frame(height:86)
        .mask(LinearGradient(stops:[.init(color:.clear,location:0),.init(color:.black,location:0.2),.init(color:.black,location:0.77),.init(color:.clear,location:1)],startPoint:.top,endPoint:.bottom))
        .mask(LinearGradient(colors:[.clear,.black,.black,.black,.clear],startPoint:.leading,endPoint:.trailing))
        .opacity(listening ? 0.94 : 0.10)
        .allowsHitTesting(false).accessibilityHidden(true)
    }
}

struct ScriptureLeaf: View {
    let reading: Reading
    let large: Bool
    var body: some View {
        VStack(spacing:14) {
            Image(systemName:"book.pages").font(.title3).foregroundStyle(Color.antiqueGold)
            Text("“" + reading.words + "”")
                .font(.system(size:large ? 30 : 24,weight:.regular,design:.serif)).italic()
                .lineSpacing(5).fixedSize(horizontal:false,vertical:true)
            Text(reading.source).foregroundStyle(Color.antiqueGold).font(.caption.weight(.semibold)).tracking(1.3)
        }
        .foregroundStyle(Color.prayerInk)
        .padding(22).frame(maxWidth:.infinity)
        .crystal(radius:18)
        .overlay(alignment:.top) { Capsule().fill(Color.champagne).frame(width:72,height:2) }
    }
}
