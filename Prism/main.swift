import Cocoa
struct Snapshot:Decodable {
 var names:[String]?=nil, logos:[String]?=nil
 let states:[String],counts:[Int?],caches:[Int?],status:String,run:String,quality:String
}
let app=NSApplication.shared
app.setActivationPolicy(.accessory)
let args=CommandLine.arguments
let aura=Bundle.main.bundlePath.hasSuffix("Studio PrismAura.app")
let names=["Prism","PrismPet",aura ? "PrismAura":"PrismCyber"]
let style=names.firstIndex{Bundle.main.bundlePath.contains("Studio "+$0+".app")} ?? 0
let quality=["eco":"节省","balanced":"均衡","precision":"精研"]
let labels=try! JSONDecoder().decode([String:String].self,from:Data(contentsOf:Bundle.main.url(forResource:"labels",withExtension:"json")!))
var width:CGFloat=302,height:CGFloat=155
let prefs=FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support/Wenkai Studio/style.txt")
let preview=args.contains("--preview")
func rgb(_ n:Int)->NSColor{NSColor(srgbRed:CGFloat(n>>16)/255,green:CGFloat(n>>8&255)/255,blue:CGFloat(n&255)/255,alpha:1)}
let hues=[rgb(0x5dffd5),rgb(0x6abeff),rgb(0xe0a0ff),rgb(0xffc365),rgb(0xff859f)], white=rgb(0xf8fbff), muted=rgb(0xb4c3dc)
let accent=[hues[0],hues[2],rgb(0x38edff)][style]
var roles=["Codex","DeepSeek","Qwen"]
func box(_ rect:NSRect,_ radius:CGFloat,_ c:NSColor,_ stroke:CGFloat=0) {
 let p=NSBezierPath(roundedRect:rect,xRadius:radius,yRadius:radius)
 c.set();p.lineWidth=stroke
 if stroke>0 {p.stroke()}else{p.fill()}
}
func dot(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ c:NSColor){
 c.setFill();NSBezierPath(ovalIn:NSRect(x:x-r,y:y-r,width:2*r,height:2*r)).fill()
}
func arc(_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ a:CGFloat,_ len:CGFloat,_ c:NSColor,_ weight:CGFloat){
 guard len>0 else{return}
 let path=NSBezierPath()
 path.appendArc(withCenter:NSPoint(x:x,y:y),radius:r,startAngle:a,endAngle:a+len)
 path.lineCapStyle = .round;path.lineWidth=weight;c.setStroke();path.stroke()
}
func txt(_ s:String,_ x:CGFloat,_ y:CGFloat,_ size:CGFloat,_ c:NSColor=white,_ align:CGFloat=0,_ bold:Bool=false){
 let f=NSFont.monospacedDigitSystemFont(ofSize:size,weight:bold ? .semibold:.medium)
 let a:[NSAttributedString.Key:Any]=[.font:f,.foregroundColor:c]
 NSGraphicsContext.saveGraphicsState();defer{NSGraphicsContext.restoreGraphicsState()}
 applyGlow(.black,3)
 s.draw(at:NSPoint(x:x-s.size(withAttributes:a).width*align,y:y),withAttributes:a)
}
let builtin=["codex","deepseek","qwen"].map { name -> NSImage in
 let im=NSImage(contentsOf:Bundle.main.url(forResource:name,withExtension:"svg")!)!
 im.size=NSSize(width:44,height:44)
 return im
}
var marks=builtin
var currentKeys=["codex","deepseek","qwen"]
func applyRoster(_ snap:Snapshot) {
    guard let names=snap.names, let keys=snap.logos,(1...5).contains(names.count),keys.count==names.count,
          names.count==snap.states.count, names.count==snap.counts.count,names.count==snap.caches.count else{return}
    if roles != names || keys != currentKeys {
        roles=names;currentKeys=keys;menuMode.last=""
        marks=keys.enumerated().map{ i,k in
            if let j=["codex","deepseek","qwen"].firstIndex(of:k){return builtin[j]}
            if k.count==64 && k.allSatisfy({$0.isHexDigit}),let im=NSImage(contentsOf:prefs.deletingLastPathComponent().appendingPathComponent("logos/"+k+".png")),im.isValid {
                im.size=NSSize(width:44,height:44);return im
            }
            let initial=String(names[i].prefix(1)).uppercased()
            return NSImage(size:NSSize(width:44,height:44),flipped:true){_ in
                txt(initial,22,1,32,white,0.5,true);return true
            }
        }
        width=302+94*CGFloat(max(0,names.count-3))
        var frame=auraPanel.frame
        frame.origin.x=frame.maxX-width;frame.size.width=width
        if let area=auraPanel.screen?.visibleFrame {frame.origin.x=max(area.minX,min(area.maxX-width,frame.origin.x))}
        auraPanel.setFrame(frame,display:true)
        glass.frame.size=frame.size;board.frame.size=frame.size
        board.toolTip=names.joined(separator:" · ")+"  |  右键设置，底栏切换缓存"
    }
    board.snap=snap;board.needsDisplay=true;menuMode.refresh()
}
func applyGlow(_ c:NSColor,_ blur:Double){
 let s=NSShadow();s.shadowColor=c;s.shadowBlurRadius=blur;s.shadowOffset = .zero;s.set()
}
func avatar(_ i:Int,_ x:CGFloat,_ y:CGFloat,_ r:CGFloat,_ mode:Int,_ t:Double){
 NSGraphicsContext.saveGraphicsState()
 defer{NSGraphicsContext.restoreGraphicsState()}
 let (l,dy,rot)=pulse(t,mode), c=hues[i]
 let active=mode != 0
 let tr=NSAffineTransform();tr.translateX(by:x,yBy:y+dy);tr.scale(by:r/20);tr.concat()
 if style==1 && active {let tilt=NSAffineTransform();tilt.rotate(byDegrees:sin(t*2)*5);tilt.concat()}
 let k=active ? 0.7+l*0.3:0.48
 if active {applyGlow(c.withAlphaComponent(k*0.66),4+l*3)}
 if style==2 {
    for j in 0..<6 {arc(0,0,21,Double(j)*60+rot*57,39,c.withAlphaComponent(k),1.3)}
    for j in [-1.0,1.0] {
        box(NSRect(x:26*j-1,y:-2,width:2,height:4),0.6,c.withAlphaComponent(k))
    }
 }else if active{
    for j in 0...1 {arc(0,0,21,rot*57+Double(j)*180,46+18*l,c.withAlphaComponent(0.78),1.35)}
 }
 func mark(_ color:NSColor,_ dx:Double=0,_ dy:Double=0){
    let size:CGFloat=style==1 ? 31:32
    let rect=NSRect(x:-size/2+dx,y:-size/2+dy,width:size,height:size)
    let ctx=NSGraphicsContext.current!.cgContext
    ctx.saveGState()
    ctx.beginTransparencyLayer(auxiliaryInfo:nil)
    ctx.setShadow(offset:.zero,blur:0,color:nil)
    marks[i].draw(in:rect,from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
    ctx.setBlendMode(.sourceIn)
    color.setFill();ctx.fill(rect)
    ctx.endTransparencyLayer();ctx.restoreGState()
 }
 if style==2 {
    let drift=active ? 1.2+0.55*sin(t*6):0.8
    mark(rgb(0xff2787).withAlphaComponent(k),drift,0.7)
    mark(rgb(0x19e9ff).withAlphaComponent(k),-drift,-0.7)
    mark(white.withAlphaComponent(k))
 } else {
    mark((style==0 ? white:c).withAlphaComponent(active ? 1:0.7))
 }
 if style==1{
    applyGlow(.clear,0)
    let px:CGFloat=[0,0,0][i]
    box(NSRect(x:px-8,y:1,width:16,height:9),4.5,rgb(0x102333))
    let blink=active && (t+Double(i)).truncatingRemainder(dividingBy:3)<0.16
    for q:CGFloat in [-1,1] {
        box(NSRect(x:px+q*3.4-1.1,y:blink ? 5:3.3,width:2.2,height:blink ? 1:4),1,white)
        dot(px+q*8,8,1.45,rgb(0xff8c98))
    }
 }
}
let auraPanel=NSPanel(contentRect:NSRect(x:0,y:0,width:width,height:height),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
class Board:NSView {
 override var isFlipped:Bool{true}
 override func acceptsFirstMouse(for event:NSEvent?)->Bool{true}
 var gross=false
 var snap=Snapshot(states:["休息中","休息中","休息中"],counts:[nil,0,0],caches:[nil,0,0],status:"等待",run:"",quality:"balanced")
 var time=0.0
 func mode(_ i:Int)->Int{
    if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion{return 0}
    return ["工作中":1,"检查中":2,"分配任务":3,"返工中":3][snap.states[i]] ?? 0
 }
 @objc func action(_ sender:NSMenuItem){
    switch sender.tag{
    case 0:gross.toggle()
    case 1:window?.level = window?.level == .floating ? .normal:.floating
    case 2:
        do{
            try FileManager.default.createDirectory(at:prefs.deletingLastPathComponent(),withIntermediateDirectories:true)
            try names[style].write(to:prefs,atomically:true,encoding:.utf8)
        }catch{NSAlert(error:error).runModal()}
    default:window?.close()
    }
    needsDisplay=true
 }
 func menuPopup(_ event:NSEvent){
    let m=NSMenu()
    let saved=(try? String(contentsOf:prefs,encoding:.utf8)) ?? "Prism"
    for (i,title) in [gross ? "扣除已知缓存":"显示含缓存总量",window?.level == .floating ? "取消置顶":"置顶","设为协作默认窗口","关闭此窗口"].enumerated(){
        let mi=m.addItem(withTitle:title,action:#selector(action(_:)),keyEquivalent:"")
        mi.target=self;mi.tag=i
        if i==2 && names[style]==saved{mi.state = .on}
    }
    NSMenu.popUpContextMenu(m,with:event,for:self)
 }
 override func rightMouseDown(with event:NSEvent){menuPopup(event)}
 override func mouseDown(with event:NSEvent){
    let p=convert(event.locationInWindow,from:nil)
    if p.y>height-26{gross.toggle();needsDisplay=true}
    else{window?.performDrag(with:event)}
 }
 override func draw(_ dirtyRect:NSRect){
    let t=time
    let bg=NSBezierPath(roundedRect:bounds,xRadius:22,yRadius:22)
    bg.addClip()
    let active=roles.indices.contains{mode($0)>0}
    let a=active ? 0.69+0.15*sin(t*1.9):0.53
    let veil:CGFloat=aura ? 0.04 : [0.09,0.04,0.22][style]
    NSGradient(starting:rgb(0x0a2130).withAlphaComponent(veil),ending:rgb(0x050d22).withAlphaComponent(veil+0.11))!.draw(in:bg,angle:74)
    if aura {
        let shift=active ? 0.07*sin(t*0.9):0
        let colors=(0...18).map { n -> NSColor in
            let hue=(Double(n)/18+shift+1.51).truncatingRemainder(dividingBy:1)
            return NSColor(calibratedHue:hue,saturation:0.68,brightness:1,alpha:1)
        }

        for (w,opacity) in [(17.0,0.012),(14.0,0.018),(11.0,0.024),(9.0,0.032),(7.0,0.045),(5.0,0.08),(3.5,0.19),(1.8,0.98)] {
            let ctx=NSGraphicsContext.current!.cgContext
            ctx.saveGState()
            ctx.addPath(NSBezierPath(roundedRect:bounds.insetBy(dx:1.6,dy:1.6),xRadius:20.4,yRadius:20.4).cgPath)
            ctx.setLineWidth(w);ctx.replacePathWithStrokedPath();ctx.clip()
            let gradient=NSGradient(colors:colors.map{$0.withAlphaComponent(opacity)})!
            gradient.draw(in:bounds,angle:27+shift*70)
            ctx.restoreGState()
        }
        if active {auraFlow(bounds,t)}
        box(bounds.insetBy(dx:0.4,dy:0.4),21.6,white.withAlphaComponent(0.55),0.8)
    }else{
    NSGraphicsContext.saveGraphicsState()
    applyGlow(accent.withAlphaComponent(a),6)
    box(bounds.insetBy(dx:1.5,dy:1.5),21,accent.withAlphaComponent(0.54),2.5)
    applyGlow(.clear,0)
    box(bounds.insetBy(dx:0.85,dy:0.85),21.2,white.withAlphaComponent(0.56),0.9)
    let rim=NSBezierPath(roundedRect:bounds.insetBy(dx:1.5,dy:1.5),xRadius:21,yRadius:21)
    rim.lineWidth=2.4
    let clip=NSGraphicsContext.current!.cgContext
    clip.addPath(rim.cgPath);clip.setLineWidth(2.4);clip.replacePathWithStrokedPath();clip.clip()
    let move=active ? 12*sin(t*1.4):0
    NSGradient(colors:[white,accent.withAlphaComponent(0.02),accent,white.withAlphaComponent(0.09),style==2 ? rgb(0xff4ead):white])!.draw(in:bounds,angle:30+move)
    NSGraphicsContext.restoreGraphicsState()
    }
    txt("STUDIO",61,10,11,white,0,true)
    txt("PRISM · AURA",111,10,11,accent,0,true)
    txt(quality[snap.quality] ?? String(format:"强度 %.1f",(Double(snap.quality) ?? 0.5)*100),width-18,9,11,muted,1)
    let v=snap.amounts(gross:gross)
    let total=v.compactMap{$0}.reduce(0,+)
    let shares=v.map{Double($0 ?? 0)/Double(max(1,total))}
    let nf=NumberFormatter();nf.numberStyle = .decimal
    func fmt(_ n:Int)->String{nf.string(from:NSNumber(value:n))!}
    for i in roles.indices{
        let state=snap.states[i],c=hues[i]
        let small=labels[state] ?? state
        let pct=(total==0 || v[i]==nil) ? "—":(shares[i]>0 && shares[i]<0.0005 ? "<0.1%":String(format:"%.1f%%",100*shares[i]))
        let sc=state=="异常" ? rgb(0xff9077):state=="休息中" ? muted:c
        do{
            let x=width/2+(CGFloat(i)-CGFloat(roles.count-1)/2)*94
            avatar(i,x,61,19,mode(i),t)
            var label=roles[i]
            while (label as NSString).size(withAttributes:[.font:NSFont.boldSystemFont(ofSize:12)]).width>84 && label.count>1 {label=String(label.dropLast(label.hasSuffix("…") ? 2:1))+"…"}
            txt(label,x,86,12,white,0.5,true)
            txt(small+"  "+pct,x,103,11,sc,0.5)
        }
    }
    box(NSRect(x:16,y:height-30,width:width-32,height:1),0.5,white.withAlphaComponent(0.13))
    txt((gross ? "含缓存":"扣已知缓存")+"  ⇄",17,height-24,10.5,muted)
    txt((snap.run.isEmpty ? "等待协作":snap.status)+"   "+fmt(total)+" tk",width-16,height-24,11,white,1,true)
 }
}
if args.contains("--icons"){
 let root=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(names[style]+".iconset")
 try FileManager.default.createDirectory(at:root,withIntermediateDirectories:true)
 for n in [16,32,128,256,512]{
    for m in 1...2{
       let size=n*m
       let bmp=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:size,pixelsHigh:size,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
       NSGraphicsContext.saveGraphicsState()
       NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:bmp)
       let tr=NSAffineTransform();tr.translateX(by:0,yBy:CGFloat(size));tr.scaleX(by:CGFloat(size)/64,yBy:-CGFloat(size)/64);tr.concat()
       box(NSRect(x:4,y:4,width:56,height:56),14,rgb(0x11182a))
       box(NSRect(x:4,y:4,width:56,height:56),14,hues[style],1)
       avatar(style,32,32,21,1,0.8)
       NSGraphicsContext.restoreGraphicsState()
       let file="icon_\(n)x\(n)"+(m==2 ? "@2x":"")+".png"
       try bmp.representation(using:.png,properties:[:])!.write(to:root.appendingPathComponent(file))
    }
 }
 exit(0)
}
if args.contains("--models"){try selectModels()}
if args.contains("--choose"){choose()}
auraPanel.isOpaque=false;auraPanel.backgroundColor = .clear
auraPanel.level = .floating;auraPanel.hidesOnDeactivate=false;auraPanel.isReleasedWhenClosed=false;auraPanel.hasShadow=true
auraPanel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
auraPanel.appearance=NSAppearance(named:.darkAqua)
let board=Board(frame:NSRect(x:0,y:0,width:width,height:height))
let glass=NSGlassEffectView(frame:board.bounds)
glass.cornerRadius=22;glass.style = (style==1 || aura) ? .regular:.clear;glass.tintColor=nil;glass.contentView=board
auraPanel.contentView=glass
let menuMode=MenuMode()
app.delegate=menuMode
menuMode.install()
let frame=NSScreen.main!.visibleFrame
auraPanel.setFrameTopLeftPoint(NSPoint(x:frame.maxX-width-22,y:frame.maxY-(aura ? 18:[18,185,352][style])))
auraPanel.setFrameAutosaveName("Studio"+names[style])
board.toolTip="拖动移动 · 底栏切换缓存 · 右键设置默认窗口。占比按已知用量计算，模型回报后更新。"
if args.contains("--motion-preview"){
    board.snap=Snapshot(states:["工作中","检查中","休息中"],counts:[26394,10220,2580],caches:[20000,0,nil],status:"预览",run:"demo",quality:"balanced")
    let dir=URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("frames")
    try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
    for i in 0..<90 {
        try autoreleasepool {
            board.time=Double(i)/20
            let bitmap=board.bitmapImageRepForCachingDisplay(in:board.bounds)!
            board.cacheDisplay(in:board.bounds,to:bitmap)
            let frame=NSImage(size:NSSize(width:330,height:201),flipped:true){rect in
                rgb(0x10182a).setFill();rect.fill()
                rgb(0x303746).setFill();NSRect(x:0,y:0,width:330,height:24).fill()
                menuMode.frames[i*2].draw(in:NSRect(x:157,y:3,width:16,height:18),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
                let img=NSImage(size:board.bounds.size);img.addRepresentation(bitmap)
                img.draw(in:NSRect(x:14,y:33,width:302,height:155),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
                return true
            }
            try frame.tiffRepresentation!.write(to:dir.appendingPathComponent(String(format:"%03d.tiff",i)))
        }
    }
    exit(0)
}
if preview{
 board.snap=Snapshot(states:["工作中","检查中","休息中"],counts:[26394,10220,2580],caches:[20000,0,nil],status:"预览",run:"demo",quality:"balanced")
 if args.contains("--idle"){board.snap=Snapshot(states:Array(repeating:"休息中",count:3),counts:[nil,0,0],caches:[nil,0,0],status:"等待协作",run:"",quality:"balanced")}
 if args.contains("--five"){
    for count in [5,2,1,3,4,5] {
        let names=Array(["Codex","DeepSeek","Qwen","Model-LongName","Runner"].prefix(count))
        let keys=Array(["codex","deepseek","qwen","",""].prefix(count))
        applyRoster(Snapshot(names:names,logos:keys,states:Array(repeating:"工作中",count:count),counts:Array(repeating:200,count:count),caches:Array(repeating:0,count:count),status:"预览",run:"test",quality:"0.50"))
        precondition(board.bounds.width==CGFloat(max(302,302+94*(count-3))) && board.snap.amounts(gross:false).count==count)
    }
 }
 let bitmap=board.bitmapImageRepForCachingDisplay(in:board.bounds)!
 board.time=1.33
 board.cacheDisplay(in:board.bounds,to:bitmap)
 let alpha=bitmap.colorAt(x: Int(bitmap.pixelsWide/3),y: Int(bitmap.pixelsHigh/2))!.alphaComponent
 print("overlay alpha",alpha)
 try bitmap.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent(names[style]+(args.contains("--five") ? "-five":args.contains("--idle") ? "-idle":"")+".png"))
 exit(0)
}
auraPanel.orderFrontRegardless()
if args.contains("--test-menu"){
    precondition(menuMode.controls.count==2 && !board.gross)
    for n in 1...10000{precondition(magnetic(Double(n)/10000)>=magnetic(Double(n-1)/10000))}
    for n in 0...3{let x=Double(n)/3;precondition(magnetic(x+0.01)==x && magnetic(x-0.01)==x)}
    precondition(compact(1234567)=="1.23M" && share(35,100)=="35%")
    board.snap=Snapshot(states:["工作中","检查中","休息中"],counts:[950000,200000,100000],caches:[800000,0,nil],status:"测试",run:"demo",quality:"balanced")
    menuMode.controls[1].performClick(nil)
    precondition(!auraPanel.isVisible && menuMode.item?.button?.image?.isTemplate==true)
    precondition(board.snap.busy==[0,1])
    let img=menuMode.item!.button!.image!
    let sample=NSImage(size:NSSize(width:img.size.width+16,height:24),flipped:true){rect in
        NSColor.darkGray.setFill();rect.fill()
        img.draw(in:NSRect(x:8,y:3,width:img.size.width,height:18),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
        return true
    }
    try sample.tiffRepresentation!.write(to:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("menu-test.tiff"))
    board.snap=Snapshot(states:["休息中","休息中","休息中"],counts:[0,0,0],caches:[nil,nil,nil],status:"等待",run:"",quality:"balanced")
    menuMode.refresh()
    precondition(board.snap.busy.isEmpty && menuMode.item!.button!.image!.size.width<img.size.width)
    precondition(menuMode.item!.button!.image!.size.width==16)
    menuMode.advance(0)
    let idleIcon=menuMode.item!.button!.image!
    menuMode.advance(0.8)
    if !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
        precondition(idleIcon.tiffRepresentation != menuMode.item!.button!.image!.tiffRepresentation)
    }
    try idleIcon.tiffRepresentation!.write(to:URL(fileURLWithPath:FileManager.default.currentDirectoryPath).appendingPathComponent("idle-test.tiff"))
    board.snap=Snapshot(states:["休息中","休息中","休息中"],counts:[50000,200,0],caches:[0,0,nil],status:"已结束",run:"demo",quality:"balanced")
    menuMode.refresh()
    precondition(menuMode.item!.button!.toolTip!.contains("50.2K"))
    for i in 0..<3 {
        var states=["排队中","待验收","休息中"]
        states[i]="工作中"
        board.snap=Snapshot(states:states,counts:[100,200,300],caches:[0,nil,nil],status:"测试",run:"demo",quality:"balanced")
        menuMode.refresh()
        precondition(board.snap.busy==[i] && !menuMode.idle)
        precondition(menuMode.item!.button!.toolTip!.contains(roles[i]))
        precondition(!menuMode.item!.button!.toolTip!.contains(roles[(i+1)%3]))
    }
    menuMode.item!.button!.performClick(nil)
    precondition(auraPanel.isVisible && menuMode.item==nil)
    menuMode.controls[0].performClick(nil)
    precondition(!auraPanel.isVisible)
    print("OK native close, minimize, template, idle, restore")
    exit(0)
}
let child=Process(),pipe=Pipe()
child.executableURL=URL(fileURLWithPath:"/usr/bin/python3")
child.arguments=["-I","-B",Bundle.main.path(forResource:"watch",ofType:"py")!]
child.standardOutput=pipe
let observer=NotificationCenter.default.addObserver(forName:NSWindow.willCloseNotification,object:auraPanel,queue:.main){_ in
 if child.isRunning{child.terminate()};app.terminate(nil)
}
let timer=Timer.scheduledTimer(withTimeInterval:1/24.0,repeats:true){_ in
 menuMode.advance(ProcessInfo.processInfo.systemUptime)
 if auraPanel.isVisible && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion && roles.indices.contains(where:{board.mode($0)>0}){
    board.time=ProcessInfo.processInfo.systemUptime;board.needsDisplay=true
 }
}
try child.run()
DispatchQueue.global().async {
    var pending=Data()
    while true{
        let part=pipe.fileHandleForReading.availableData
        if part.isEmpty {break}
        pending.append(part)
        while let i=pending.firstIndex(of:10) {
            let line=pending[..<i]
            if let snap=try? JSONDecoder().decode(Snapshot.self,from:line){
                DispatchQueue.main.async {applyRoster(snap)}
            }
            pending.removeSubrange(...i)
        }
    }
}
app.run()
