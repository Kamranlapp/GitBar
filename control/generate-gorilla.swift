import Foundation
import CoreGraphics
let p = CGMutablePath()
p.move(to: CGPoint(x: 95,y: 418))
p.addLine(to: CGPoint(x: 136,y: 418))
p.addCurve(to: CGPoint(x:132,y:403), control1: CGPoint(x:141,y:415), control2: CGPoint(x:129,y:409))
p.addCurve(to: CGPoint(x:189,y:300), control1: CGPoint(x:146,y:382), control2: CGPoint(x:180,y:365))
p.addCurve(to: CGPoint(x:191,y:328), control1: CGPoint(x:196,y:308), control2: CGPoint(x:197,y:320))
p.addCurve(to: CGPoint(x:294,y:310), control1: CGPoint(x:226,y:338), control2: CGPoint(x:264,y:330))
p.addCurve(to: CGPoint(x:271,y:266), control1: CGPoint(x:281,y:299), control2: CGPoint(x:274,y:280))
p.addCurve(to: CGPoint(x:305,y:320), control1: CGPoint(x:280,y:280), control2: CGPoint(x:301,y:303))
p.addCurve(to: CGPoint(x:337,y:372), control1: CGPoint(x:303,y:344), control2: CGPoint(x:324,y:360))
p.addCurve(to: CGPoint(x:354,y:407), control1: CGPoint(x:348,y:384), control2: CGPoint(x:358,y:396))
p.addCurve(to: CGPoint(x:346,y:422), control1: CGPoint(x:345,y:409), control2: CGPoint(x:340,y:415))
p.addLine(to: CGPoint(x:392,y:422))
p.addCurve(to: CGPoint(x:405,y:405), control1: CGPoint(x:403,y:422), control2: CGPoint(x:405,y:415))
p.addCurve(to: CGPoint(x:359,y:213), control1: CGPoint(x:405,y:330), control2: CGPoint(x:386,y:254))
p.addCurve(to: CGPoint(x:307,y:182), control1: CGPoint(x:344,y:192), control2: CGPoint(x:327,y:183))
p.addCurve(to: CGPoint(x:374,y:221), control1: CGPoint(x:341,y:177), control2: CGPoint(x:360,y:197))
p.addCurve(to: CGPoint(x:386,y:230), control1: CGPoint(x:379,y:228), control2: CGPoint(x:378,y:231))
p.addCurve(to: CGPoint(x:424,y:194), control1: CGPoint(x:413,y:228), control2: CGPoint(x:428,y:212))
p.addCurve(to: CGPoint(x:417,y:172), control1: CGPoint(x:423,y:185), control2: CGPoint(x:417,y:180))
p.addCurve(to: CGPoint(x:403,y:162), control1: CGPoint(x:415,y:168), control2: CGPoint(x:403,y:169))
p.addCurve(to: CGPoint(x:409,y:145), control1: CGPoint(x:401,y:155), control2: CGPoint(x:410,y:151))
p.addCurve(to: CGPoint(x:390,y:124), control1: CGPoint(x:407,y:136), control2: CGPoint(x:397,y:132))
p.addCurve(to: CGPoint(x:348,y:87), control1: CGPoint(x:381,y:110), control2: CGPoint(x:370,y:89))
p.addCurve(to: CGPoint(x:296,y:110), control1: CGPoint(x:327,y:82), control2: CGPoint(x:310,y:93))
p.addLine(to: CGPoint(x:229,y:193))
p.addCurve(to: CGPoint(x:175,y:224), control1: CGPoint(x:211,y:215), control2: CGPoint(x:204,y:218))
p.addCurve(to: CGPoint(x:104,y:304), control1: CGPoint(x:127,y:233), control2: CGPoint(x:104,y:266))
p.addLine(to: CGPoint(x:104,y:335))
p.addCurve(to: CGPoint(x:88,y:383), control1: CGPoint(x:104,y:350), control2: CGPoint(x:88,y:365))
p.addLine(to: CGPoint(x:88,y:412))
p.addQuadCurve(to: CGPoint(x:95,y:418), control: CGPoint(x:88,y:418))
p.closeSubpath()
let stroke = p.copy(strokingWithWidth: 19, lineCap: .round, lineJoin: .round, miterLimit: 10)
var out = ""
func pt(_ p: CGPoint) -> String { String(format: "%.3f %.3f", (p.x-75)*0.23+8, (p.y-425)*0.23+4) }
stroke.applyWithBlock { e in
 let p = e.pointee.points
 switch e.pointee.type {
 case .moveToPoint: out += "M" + pt(p[0])
 case .addLineToPoint: out += "L" + pt(p[0])
 case .addQuadCurveToPoint: out += "Q" + pt(p[0]) + " " + pt(p[1])
 case .addCurveToPoint: out += "C" + pt(p[0]) + " " + pt(p[1]) + " " + pt(p[2])
 case .closeSubpath: out += "Z"
 @unknown default: break
 }
}
print(out)
