import Cocoa
func magnetic(_ x:Double)->Double{
    let v=min(1,max(0,x)),anchor=(v*3).rounded()/3, d=abs(v-anchor)
    if d<=0.012{return anchor}
    if d>=0.045{return v}
    return anchor+(v-anchor)*(d-0.012)/0.033
}
final class ChoicePanel:NSPanel {override var canBecomeKey:Bool{true}}
final class Dial:NSView {
    override var isFlipped:Bool{true}
    override var acceptsFirstResponder:Bool{true}
    var value=0.5
    var moving=false
    var tick=0.0
    func track(_ e:NSEvent){
        let x=convert(e.locationInWindow,from:nil).x
        value=magnetic((x-44)/360)
        needsDisplay=true
    }
    override func mouseDown(with e:NSEvent){
        let p=convert(e.locationInWindow,from:nil)
        if (107...175).contains(p.y){moving=true;track(e)}
        else if p.y<65{window?.performDrag(with:e)}
    }
    override func mouseDragged(with e:NSEvent){if moving{track(e)}}
    override func mouseUp(with e:NSEvent){if moving{track(e);moving=false}}
    override func keyDown(with e:NSEvent){
        switch e.keyCode{
        case 123,124:value=min(1,max(0,value+(e.keyCode==123 ? -0.01:0.01)));needsDisplay=true
        case 53:cancel()
        default:super.keyDown(with:e)
        }
    }
    @objc func cancel(){app.abortModal()}
    @objc func begin(){app.stopModal(withCode:.OK)}
    override func draw(_ dirtyRect:NSRect){
        let bg=NSBezierPath(roundedRect:bounds,xRadius:22,yRadius:22)
        bg.addClip()
        NSGradient(starting:rgb(0x122738).withAlphaComponent(0.68),ending:rgb(0x110f28).withAlphaComponent(0.74))!.draw(in:bg,angle:55)
        let colors=(0...16).map{NSColor(calibratedHue:(Double($0)/16+tick/12+0.44).truncatingRemainder(dividingBy:1),saturation:0.67,brightness:1,alpha:1)}
        let gradient=NSGradient(colors:colors)!
        func paint(_ path:NSBezierPath,_ w:CGFloat){
            let ctx=NSGraphicsContext.current!.cgContext
            ctx.saveGState();ctx.addPath(path.cgPath);ctx.setLineWidth(w);ctx.replacePathWithStrokedPath();ctx.clip()
            gradient.draw(in:bounds,angle:15);ctx.restoreGState()
        }
        paint(NSBezierPath(roundedRect:bounds.insetBy(dx:1.5,dy:1.5),xRadius:20.5,yRadius:20.5),2.6)
        auraFlow(bounds,tick)
        txt("STUDIO   PRISM · AURA",28,21,11,accent,0,true)
        txt("选择本次协作程度",27,45,22,white,0,true)
        txt("Codex 参与强度",419,29,11,muted,1)
        txt(String(format:"%.1f",value*100),419,43,26,white,1,true)
        txt("越向右，越多模块由 Codex 直接完成",28,80,12,muted)
        let rail=NSBezierPath();rail.move(to:.init(x:44,y:126));rail.line(to:.init(x:404,y:126))
        applyGlow(hues[1],8);box(NSRect(x:42,y:124,width:364,height:4),2,white.withAlphaComponent(0.45));applyGlow(.clear,0)
        paint(rail,4)
        for i in 0...3{
            let x=CGFloat(44+i*120)
            dot(x,126,5,white);dot(x,126,3,colors[2+i*4])
            txt(["节约","优化","协同","深度"][i],x,149,13,abs(value-Double(i)/3)<0.05 ? white:muted,0.5,true)
        }
        let x=44+360*value
        applyGlow(colors[Int(value*15)],11);dot(x,126,14,white);applyGlow(.clear,0)
        NSGraphicsContext.saveGraphicsState()
        let rect=NSRect(x:x-12,y:114,width:24,height:24)
        NSBezierPath(ovalIn:rect).addClip();gradient.draw(in:rect,angle:tick*45)
        NSGraphicsContext.restoreGraphicsState()
        dot(x,126,7,rgb(0x193245));dot(x-2,123,2.6,white)
        let desc=value<0.25 ? "优先外派可验证模块，Codex 负责验收。":value<0.5 ? "普通模块协作完成，重要模块逐步交回 Codex。":value<0.85 ? "Codex 主写关键模块，外派较简单的独立任务。":"Codex 主写实现，其他模型仅辅助整理与审查。"
        txt(desc,28,189,13,white)
        txt("分值表示参与强度，不代表 Token 百分比。",28,213,11,muted)
    }
}
func choose()->Never {
    let rect=NSRect(x:0,y:0,width:448,height:303)
    let w=ChoicePanel(contentRect:rect,styleMask:[.borderless],backing:.buffered,defer:false)
    let dial=Dial(frame:rect),g=NSGlassEffectView(frame:rect)
    g.cornerRadius=22;g.contentView=dial;w.contentView=g
    w.backgroundColor = .clear;w.isOpaque=false;w.appearance=NSAppearance(named:.darkAqua)
    w.level = .floating;w.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
    for i in 0...1{
        let b=NSButton(title:i==0 ? "取消":"确认并开始",target:dial,action:i==0 ? #selector(Dial.cancel):#selector(Dial.begin))
        b.frame=NSRect(x:i==0 ? 210:296,y:247,width:i==0 ? 78:124,height:32)
        b.bezelStyle = .rounded
        if i==1{b.bezelColor=rgb(0x326ac5)}
        dial.addSubview(b)
    }
    w.center();w.makeKeyAndOrderFront(nil);w.makeFirstResponder(dial)
    if args.contains("--picker-preview"){
        let bitmap=dial.bitmapImageRepForCachingDisplay(in:rect)!
        dial.cacheDisplay(in:rect,to:bitmap)
        try! bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:"Picker.png"))
        exit(0)
    }
    app.activate(ignoringOtherApps:true)
    let start=ProcessInfo.processInfo.systemUptime
    let t=Timer(timeInterval:1/24,repeats:true){_ in
        if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {dial.tick=ProcessInfo.processInfo.systemUptime-start;dial.needsDisplay=true}
        if args.contains("--test-cancel") && ProcessInfo.processInfo.systemUptime-start>1 {app.abortModal()}
    }
    RunLoop.main.add(t,forMode:.modalPanel)
    guard app.runModal(for:w) == .OK else{exit(2)}
    print(String(format:"%.6f",locale:Locale(identifier:"en_US_POSIX"),dial.value));exit(0)
}
