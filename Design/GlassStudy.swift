import SwiftUI

enum Card: String, CaseIterable {
    case CastleEdgeRoad, CastleWallRoad, CastleTube, CastleSides, CastleWallJunction, MonasteryRoad

    // Coordinates in hundredths of the original, unrotated card.
    var town: Path {
        var p = Path()
        func cap() {
            var q = Path()
            q.move(to: .init(x: 0,y: 0))
            q.addCurve(to: .init(x: 100,y: 0), control1: .init(x: 34,y: 46), control2: .init(x: 66,y: 46))
            q.closeSubpath()
            p.addPath(q)
        }
        switch self {
        case .CastleEdgeRoad:
            p.move(to: .zero)
            p.addLine(to: .init(x:100,y:0))
            p.addLine(to: .init(x:100,y:100))
            p.addCurve(to: .zero, control1: .init(x:80,y:24), control2: .init(x:25,y:55))
        case .CastleTube:
            p.move(to: .zero)
            p.addCurve(to: .init(x:100,y:0),control1:.init(x:30,y:29),control2:.init(x:70,y:29))
            p.addLine(to: .init(x:100,y:100))
            p.addCurve(to: .init(x:0,y:100),control1:.init(x:70,y:71),control2:.init(x:30,y:71))
        case .CastleSides:
            cap()
            let bottom = p.applying(.init(a:1,b:0,c:0,d:-1,tx:0,ty:100))
            p.addPath(bottom)
        case .MonasteryRoad: return p
        default: cap()
        }
        p.closeSubpath()
        return p
    }

    var road: Path {
        var p = Path()
        func start(_ x: CGFloat, _ y: CGFloat) { p.move(to:.init(x:x,y:y)) }
        func bend(_ a: CGFloat,_ b: CGFloat,_ c: CGFloat,_ d: CGFloat,_ x: CGFloat,_ y: CGFloat) {
            p.addCurve(to:.init(x:x,y:y),control1:.init(x:a,y:b),control2:.init(x:c,y:d))
        }
        switch self {
        case .CastleEdgeRoad:
            start(-5,50); bend(45,50,50,38,50,105)
        case .CastleWallRoad:
            start(-5,50); bend(18,50,34,61,50,48); bend(66,35,77,50,105,50)
        case .CastleWallJunction:
            start(-5,50); bend(20,50,28,40,50,56); bend(68,66,80,50,105,50)
            start(50,56); bend(57,70,47,83,50,105)
        case .MonasteryRoad:
            start(50,50); bend(28,68,50,74,50,105)
        default: break
        }
        return p.strokedPath(.init(lineWidth:8,lineCap:.round,lineJoin:.round)).normalized()
    }
}

struct Silhouette: Shape {
    let source: Path
    func path(in rect: CGRect) -> Path {
        source.applying(CGAffineTransform(translationX:rect.minX,y:rect.minY)
            .scaledBy(x:rect.width/100,y:rect.height/100))
    }
}

struct Gate: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.addLines([CGPoint(x:0,y:0),.init(x:4,y:0),.init(x:4,y:4),.init(x:8,y:4),.init(x:8,y:0),.init(x:12,y:0),.init(x:12,y:4),.init(x:16,y:4),.init(x:16,y:0),.init(x:20,y:0),.init(x:20,y:7),.init(x:18,y:9),.init(x:18,y:18),.init(x:13,y:18),.init(x:13,y:14)])
        p.addCurve(to:.init(x:7,y:14),control1:.init(x:13,y:10),control2:.init(x:7,y:10))
        for point in [CGPoint(x:7,y:18),.init(x:2,y:18),.init(x:2,y:9),.init(x:0,y:7)] { p.addLine(to:point) }
        p.closeSubpath()
        return p.applying(.init(scaleX:rect.width/20,y:rect.height/18))
    }
}

struct StudyTile: View {
    let card: Card
    let clear: Bool
    let mode: Int
    @Environment(\.appearsActive) private var active
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let city = Silhouette(source:card.town)
            let lane = Silhouette(source:card.road)
            let material: Glass = clear ? .clear : .regular
            ZStack {
                LinearGradient(colors:[Color(red:0.61,green:0.85,blue:0.66),Color(red:0.15,green:0.58,blue:0.49)],startPoint:.topLeading,endPoint:.bottomTrailing)
                Ellipse().fill(.mint.opacity(0.29)).frame(width:w*1.6,height:w).rotationEffect(.degrees(-28)).position(x:w*0.64,y:w*0.90)
                Ellipse().fill(.yellow.opacity(0.11)).frame(width:w*1.4,height:w).rotationEffect(.degrees(22)).position(x:w*0.25,y:w*0.06)
                if !card.road.isEmpty {
                    if !active { lane.fill(.white.opacity(0.74)) }
                    Color.clear.glassEffect(material.tint(.white.opacity(0.67)),in:lane)
                }
                if !card.town.isEmpty {
                    if !active && !clear { city.fill(.orange.opacity(0.65)) }
                    Color.clear.glassEffect(material.tint(clear ? .white.opacity(0.16) : .orange.opacity(0.52)),in:city)
                    if mode == 0 {
                    let center: CGPoint = card == .CastleEdgeRoad ? .init(x:0.73,y:0.22) : card == .CastleTube ? .init(x:0.5,y:0.5) : .init(x:0.5,y:0.151)
                    Gate().fill(.white).frame(width:w*0.15,height:w*0.135).position(x:w*center.x,y:w*center.y)
                    if card == .CastleSides {
                        Gate().fill(.white).frame(width:w*0.15,height:w*0.135).position(x:w/2,y:w*0.85)
                    }
                }
                }
                if mode == 2 {
                    IconDetails(card:card)
                } else if mode == 1 {
                    Details(card:card)
                } else if card == .MonasteryRoad || card == .CastleWallJunction {
                    let abbey = card == .MonasteryRoad
                    Image(systemName:abbey ? "building.columns.fill" : "house.fill")
                        .font(.system(size:w*(abbey ? 0.21 : 0.10),weight:.medium))
                        .foregroundStyle(.white)
                        .frame(width:w*(abbey ? 0.42 : 0.21),height:w*(abbey ? 0.42 : 0.21))
                        .glassEffect(.regular.tint(abbey ? .indigo : .teal),in:Circle())
                        .position(x:w/2,y:w*(abbey ? 0.46 : 0.56))
                }
            }.frame(width:w,height:w).clipped()
        }.aspectRatio(1,contentMode:.fit)
    }
}

@main struct Study: App {
    @State private var clear = false
    @State private var mode = 4
    @State private var compare = false
    @State private var small = false
    @State private var turns = 0
    var body: some Scene {
        Window("Карточки · Города и сады",id:"study") {
            VStack(spacing:20) {
                HStack {
                    Picker("Стекло",selection:$clear) {
                        Text("Тёплое").tag(false)
                        Text("Прозрачное").tag(true)
                    }.pickerStyle(.segmented).labelsHidden().frame(width:240)
                    Picker("Детали",selection:$mode) {
                        Text("Знаки").tag(0)
                        Text("Матовые").tag(1)
                        Text("Слои").tag(2)
                        Text("Квартал").tag(3)
                        Text("Архитектура").tag(4)
                    }.pickerStyle(.segmented).labelsHidden().frame(width:460)
                    Spacer()
                    Button("Повернуть",systemImage:"rotate.right") { turns = (turns+1)%4 }
                }
                if compare && mode >= 3 {
                    HStack(spacing:24) {
                        ForEach(0..<3) { index in
                            VStack(alignment:.leading,spacing:12) {
                                Text((mode == 4 ? ["Оригинал","Квартал","Архитектура"] : ["Оригинал","Слои","Квартал"])[index]).font(.title2.bold())
                                ZStack {
                                    if index == 2 || (mode == 4 && index == 1) {
                                        WallRoad(clear:clear,architecture:mode == 4 && index == 2)
                                    } else if index == 1 {
                                        StudyTile(card:.CastleWallRoad,clear:clear,mode:2)
                                    } else if let url = Bundle.main.url(forResource:"CastleWallRoad0",withExtension:"png"), let image = NSImage(contentsOf:url) {
                                        Image(nsImage:image).resizable().aspectRatio(1,contentMode:.fit)
                                    }
                                }.aspectRatio(1,contentMode:.fit)
                                .clipShape(RoundedRectangle(cornerRadius:small ? 5 : 18))
                                .rotationEffect(.degrees(Double(turns)*90))
                                .frame(maxWidth:small ? 108 : .infinity)
                            }.frame(maxWidth:.infinity)
                        }
                    }

                } else {
                HStack(spacing:32) {
                    ForEach([false,true],id:\.self) { glass in
                        VStack(alignment:.leading,spacing:12) {
                            Text(glass ? ["Знаки","Матовые","Слои","Квартал","Архитектура"][mode] : "Оригинал").font(.title2.bold())
                            LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:10),count:3),spacing:10) {
                                ForEach(Card.allCases,id:\.self) { card in
                                    ZStack {
                                        if glass && mode >= 3 {
                                            WallRoad(clear:clear,architecture:mode == 4,card:card)
                                        } else if glass {
                                            StudyTile(card:card,clear:clear,mode:mode)
                                        } else if let url = Bundle.main.url(forResource:card.rawValue+"0",withExtension:"png"),let image = NSImage(contentsOf:url) {
                                            Image(nsImage:image).resizable().aspectRatio(1,contentMode:.fit)
                                        }
                                    }.aspectRatio(1,contentMode:.fit)
                                    .clipShape(RoundedRectangle(cornerRadius:small ? 5 : 16))
                                    .rotationEffect(.degrees(Double(turns)*90))
                                    .frame(maxWidth:small ? 108 : .infinity)
                                    .help(card.rawValue)
                                }
                            }
                        }
                    }
                }
                }
                HStack(spacing:24) {
                    if mode >= 3 { Toggle("Сравнить одну карточку",isOn:$compare) }
                    Toggle("Игровой размер · 108 пт",isOn:$small)
                }.toggleStyle(.switch)
            }.padding(26).frame(minWidth:920,idealWidth:1120)
            .onAppear { NSApp.activate() }
        }.windowResizability(.contentSize)
    }
}
