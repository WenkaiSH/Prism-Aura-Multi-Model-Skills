import Cocoa

// macOS dims the standard controls on a non-activating panel.
// Keep the native button for keyboard, VoiceOver, target and action.
final class TrafficFace: NSView {
    var close=false
    override func hitTest(_ point:NSPoint)->NSView? { nil }
    override func draw(_ dirtyRect:NSRect) {
        let r=min(bounds.width,bounds.height)/2-0.5
        let x=bounds.midX,y=bounds.midY
        dot(x,y,r,close ? rgb(0xff5f57):rgb(0xffbd2e))
        let ink=close ? rgb(0x740b07):rgb(0x865300)
        arc(x,y,r,0,360,ink.withAlphaComponent(0.36),0.65)
        let p=NSBezierPath()
        let a=close ? r*0.41:r*0.55
        p.move(to:NSPoint(x:x-a,y:close ? y-a:y))
        p.line(to:NSPoint(x:x+a,y:close ? y+a:y))
        if close {
            p.move(to:NSPoint(x:x-a,y:y+a));p.line(to:NSPoint(x:x+a,y:y-a))
        }
        ink.setStroke();p.lineWidth=1.4;p.lineCapStyle = .round;p.stroke()
    }
}
extension Snapshot {
    var resting:Bool {busy.isEmpty && (run.isEmpty || status=="已结束")}
}
func beams(_ center:NSPoint,_ h:CGFloat,_ time:Double,small:Bool=false) {
    NSGraphicsContext.saveGraphicsState()
    defer{NSGraphicsContext.restoreGraphicsState()}
    let shift=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0:time*0.53
    let line:CGFloat=small ? 2:3.8
    func pos(_ a:Double)->NSPoint {
        NSPoint(x:center.x+h*0.27*sin(2*a), y:center.y-h*0.49*cos(a))
    }
    for i in 0..<3 {
        let c=hues[i]
        let a=shift+Double(i)*2*Double.pi/3
        let path=NSBezierPath()
        let gap=small ? 0.095:0.056
        for j in 0...72 {
            let point=pos(a+gap+(2*Double.pi/3-2*gap)*Double(j)/72)
            if j==0{path.move(to:point)}else{path.line(to:point)}
        }
        path.lineCapStyle = .round;path.lineJoinStyle = .round
        applyGlow(.clear,0)
        rgb(0x071e33).withAlphaComponent(0.82).setStroke()
        path.lineWidth=line+(small ? 1.25:2);path.stroke()
        applyGlow(c.withAlphaComponent(0.95),small ? 0.9:7)
        c.setStroke();path.lineWidth=line;path.stroke()
        applyGlow(.clear,0)
        white.withAlphaComponent(small ? 0.34:0.78).setStroke()
        path.lineWidth=small ? 0.45:1.05;path.stroke()
    }
}

// Move in points along the perimeter, including the corner arcs.
func auraFlow(_ bounds:NSRect,_ t:Double) {
    let radius=20.4, inset=1.6
    let rect=bounds.insetBy(dx:inset,dy:inset)
    let u=rect.width-2*radius, v=rect.height-2*radius
    let q=radius*Double.pi/2
    let length=2*(u+v)+4*q
    func point(_ d:Double)->NSPoint {
        var a=(d+length).truncatingRemainder(dividingBy:length)
        let centers=[(rect.maxX-radius,rect.minY+radius),(rect.maxX-radius,rect.maxY-radius),(rect.minX+radius,rect.maxY-radius),(rect.minX+radius,rect.minY+radius)]
        for j in 0...3 {
            let edge=j%2==0 ? u:v
            if a<=edge {
                switch j {
                case 0:return .init(x:rect.minX+radius+a,y:rect.minY)
                case 1:return .init(x:rect.maxX,y:rect.minY+radius+a)
                case 2:return .init(x:rect.maxX-radius-a,y:rect.maxY)
                default:return .init(x:rect.minX,y:rect.maxY-radius-a)
                }
            }
            a-=edge
            if a<=q {
                let angle=a/radius+Double(j-1)*Double.pi/2
                return .init(x:centers[j].0+radius*cos(angle),y:centers[j].1+radius*sin(angle))
            }
            a-=q
        }
        return .init(x:rect.minX+radius,y:rect.minY)
    }
    NSGraphicsContext.saveGraphicsState()
    defer{NSGraphicsContext.restoreGraphicsState()}
    for i in 0...2 {
        let head=length*((t/5.8).truncatingRemainder(dividingBy:1)+Double(i)/3)
        let c=NSColor(calibratedHue:(0.46+Double(i)/3+t/14).truncatingRemainder(dividingBy:1),saturation:0.63,brightness:1,alpha:1)
        func trail(_ span:Int,_ w:CGFloat,_ color:NSColor,_ blur:CGFloat){
            let p=NSBezierPath()
            p.move(to:point(head-Double(span)))
            for n in stride(from:span-1,through:0,by:-1){p.line(to:point(head-Double(n)))}
            p.lineWidth=w;p.lineCapStyle = .round;p.lineJoinStyle = .round
            applyGlow(blur>0 ? c:.clear,blur)
            color.setStroke();p.stroke()
        }
        trail(133,5,c.withAlphaComponent(0.12),10)
        trail(97,4,c.withAlphaComponent(0.35),7)
        trail(61,3.2,c.withAlphaComponent(0.72),4)
        for j in 0..<15 {
            let k=Double(j)/14
            trail(60-4*j,2.45-k*0.85,white.withAlphaComponent(0.024+0.27*k*k),0)
        }
        applyGlow(white,4);dot(point(head).x,point(head).y,1.8,white)
    }
}
