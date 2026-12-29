import SwiftUI

extension Color {
    static let honey = Color(red: 1,green: 0.83,blue: 0.59)
}

extension View {
    func crystal(radius: CGFloat = 32) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius,style: .continuous)
        return background(.ultraThinMaterial,in: shape)
            .background(LinearGradient(colors: [.black.opacity(0.28),Color(red: 0.13,green: 0.09,blue: 0.13).opacity(0.78)],startPoint: .topLeading,endPoint: .bottomTrailing),in: shape)
            .overlay(shape.stroke(LinearGradient(colors: [.white.opacity(0.55),.white.opacity(0.06),.honey.opacity(0.26)],startPoint: .topLeading,endPoint: .bottomTrailing),lineWidth: 0.9).allowsHitTesting(false))
            .shadow(color: .black.opacity(0.17),radius: 20,y: 10)
    }
    func editorial(_ size: CGFloat = 29) -> some View {
        font(.system(size: size,weight: .medium,design: .serif)).fixedSize(horizontal: false,vertical: true)
    }
    func eyebrow() -> some View {
        font(.caption2.bold()).tracking(2).textCase(.uppercase).foregroundStyle(Color.honey)
    }
}

struct GoldButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.headline).foregroundStyle(Color(red: 0.19,green: 0.11,blue: 0.08))
            .frame(maxWidth: .infinity,minHeight: 52)
            .background(LinearGradient(colors: [.init(red: 1,green: 0.91,blue: 0.76),.init(red: 0.94,green: 0.69,blue: 0.43)],startPoint: .topLeading,endPoint: .bottomTrailing),in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

struct SoftButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.subheadline.weight(.medium)).padding(.horizontal,13).frame(minHeight: 44)
            .foregroundStyle(configuration.role == .destructive ? Color.pink : .white)
            .background(.white.opacity(configuration.isPressed ? 0.27 : 0.1),in: Capsule())
    }
}

struct BreathLight: View {
    let expanded: Bool
    var body: some View {
        ZStack {
            ForEach(0..<4) { i in
                Circle().stroke(Color.honey.opacity(0.75 - Double(i)*0.15),lineWidth: 1)
                    .padding(CGFloat(i)*9)
            }
            Image(systemName: "flame.fill").font(.title).foregroundStyle(Color.honey)
        }
        .background(RadialGradient(colors: [.orange.opacity(0.55),.clear],center: .center,startRadius: 0,endRadius: 72))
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
