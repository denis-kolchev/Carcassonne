import SwiftUI

struct Details: View {
    let card: Card
    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width/100, y: size.height/100)
            let ivory = Color(red:1, green:0.964, blue:0.82)
            let sand = Color(red:0.91, green:0.74, blue:0.49)
            let clay = Color(red:0.85, green:0.30, blue:0.15)
            let peach = Color(red:1, green:0.57, blue:0.28)
            let ink = Color(red:0.33, green:0.20, blue:0.16)
            let pine = Color(red:0.06, green:0.38, blue:0.31)
            func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ tint: Color,_ r: CGFloat = 0.4) {
                context.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(tint))
            }
            func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ tint: Color) {
                context.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(tint))
            }
            func triangle(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ tint: Color) {
                var p = Path()
                p.addLines([CGPoint(x:x-w/2,y:y),.init(x:x,y:y-h),.init(x:x+w/2,y:y)])
                p.closeSubpath()
                context.fill(p,with:.color(tint))
            }
            func grove(_ x: CGFloat,_ y: CGFloat,_ s: CGFloat = 1) {
                for (dx,dy,k): (CGFloat,CGFloat,CGFloat) in [(0,-3,1.1),(-3,0,0.85),(2.5,1,0.75)] {
                    let a = x+dx*s, b = y+dy*s, r = k*s
                    oval(a+1,b+1,6*r,2*r,pine.opacity(0.22))
                    box(a-0.4*r,b-3*r,0.8*r,3.8*r,pine)
                    oval(a,b-3.5*r,5*r,6*r,pine.opacity(0.83))
                    oval(a-0.6*r,b-4.4*r,3.8*r,4.5*r,Color(red:0.4,green:0.72,blue:0.43))
                }
            }
            func house(_ x: CGFloat,_ y: CGFloat,_ s: CGFloat = 1,_ tower: Bool = false) {
                let h = (tower ? 11.0 : 5.4)*s
                let w = (tower ? 6.6 : 8.5)*s
                let a = x-w/2, b = y-h
                oval(x+1,y,w+3*s,2.5*s,ink.opacity(0.18))
                box(a,b,w,h,sand)
                box(a,b,w*0.66,h,ivory)
                box(x-2*s,y-3.4*s,1.9*s,3.5*s,ink,0.95*s)
                box(x+1.7*s,b+1.1*s,1.1*s,1.8*s,ink.opacity(0.76))
                if tower {
                    box(x-2*s,b+1*s,1.9*s,3*s,ink,0.95*s)
                    box(a-0.5*s,b+4.7*s,w+s,0.8*s,ivory)
                }
                let roof = (tower ? 6.6 : 4.5)*s
                triangle(x,b+0.6*s,w+2*s,roof,clay)
                triangle(x-0.85*s,b+0.6*s,w*0.72,roof*0.86,peach)
            }
            // Reuse the city's boundary, clipping out the open tile edges.
            if !card.town.isEmpty {
                var wall = context
                wall.clip(to:Path(CGRect(x:2,y:2,width:96,height:96)))
                for (width,tint): (CGFloat,Color) in [(3.6,ink.opacity(0.25)),(2.4,ivory.opacity(0.87))] {
                    wall.stroke(card.town,with:.color(tint),lineWidth:width)
                }
            }
            func bastion(_ x: CGFloat,_ y: CGFloat) {
                box(x-2.4,y-3,4.8,5.6,sand,1)
                box(x-2.4,y-3,3.1,5.6,ivory,0.8)
                box(x-0.8,y-1.4,1.1,2,ink,0.5)
                triangle(x,y-2,6.5,4,clay)
            }
            func district(_ y: CGFloat) {
                house(34,y-3,0.83)
                house(66,y-3,0.91)
                house(43,y+1,1.1)
                house(57,y+1,0.96)
                house(50,y+3,1.15,true)
            }
            switch card {
            case .CastleEdgeRoad:
                district(20)
                house(72,30,1.12)
                house(83,23,0.94,true)
                house(87,42,1.14)
                bastion(22,24)
                bastion(52,41)
                bastion(83,65)
                grove(22,82,1.25)
                grove(75,87,0.85)
            case .CastleTube:
                district(47)
                house(16,46,1.25,true)
                house(82,43,1.18)
                house(27,62,1.05)
                house(69,62,1.14,true)
                house(53,68,1.1)
                for x: CGFloat in [22,78] { bastion(x,15); bastion(x,85) }
            case .CastleWallRoad, .CastleWallJunction, .CastleSides:
                district(22)
                for x: CGFloat in [24,76] { bastion(x,26) }
                if card == .CastleSides {
                    district(87)
                    for x: CGFloat in [24,76] { bastion(x,74) }
                    grove(17,57)
                    grove(75,52,0.78)
                } else {
                    grove(20,81,1.12)
                    grove(81,87,0.78)
                    if card == .CastleWallJunction {
                        house(44,55,0.95)
                        house(57,56,0.78)
                        house(50,63,1.03)
                    }
                }
            case .MonasteryRoad:
                grove(21,39,1.21)
                grove(77,73)
                grove(72,23,0.68)
                oval(50,58,39,7,pine.opacity(0.22))
                house(56,58,2.45)
                house(41,58,1.96,true)
                box(40.4,17,1.2,8,ink)
                box(38.3,19,5.4,1.2,ink)
            }
        }.allowsHitTesting(false)
    }
}
