import Cocoa

extension Snapshot {
    func amounts(gross:Bool) -> [Int?] {
        counts.indices.map { i in counts[i].map { max(0,$0-(gross ? 0:(caches[i] ?? 0))) } }
    }
    var busy:[Int] {
        states.indices.filter { ["工作中","检查中","分配任务","返工中"].contains(states[$0]) }
    }
}
func compact(_ n:Int)->String {
    if n >= 999995 { return String(format:"%.2fM", Double(n)/1e6) }
    if n >= 1000 { return String(format:"%.1fK", Double(n)/1000) }
    return String(n)
}
func share(_ value:Int?,_ sum:Int)->String {
    guard let n=value, sum>0 else{return "—"}
    if n>0 && n*100<sum{return "<1%"}
    if n<sum && n*100>99*sum{return ">99%"}
    return String(format:"%.0f%%",Double(n)*100/Double(sum))
}

final class MenuMode:NSObject,NSApplicationDelegate {
    var item:NSStatusItem?
    var last=""
    var idle=false
    let frames=(0..<180).map { index in
        NSImage(size:NSSize(width:16,height:18),flipped:true){_ in
            beams(NSPoint(x:8,y:9),14.8,Double(index)*2*Double.pi/(180*0.53),small:true)
            return true
        }
    }
    func advance(_ seconds:Double){
        guard idle,let button=item?.button else{return}
        let index=NSWorkspace.shared.accessibilityDisplayShouldReduceMotion ? 0:Int(seconds*24)%frames.count
        if button.image !== frames[index]{button.image=frames[index]}
    }
    var controls=[NSButton]()
    func install(){
        for (i,type) in [NSWindow.ButtonType.closeButton,.miniaturizeButton].enumerated(){
            guard let b=NSWindow.standardWindowButton(type,for:[.titled,.closable,.miniaturizable]) else {continue}
            b.setFrameOrigin(NSPoint(x:13+21*i,y:17-Int(b.frame.height)/2))
            b.target=self
            b.action=i==0 ? #selector(closeWindow):#selector(minimize)
            b.toolTip=i==0 ? "关闭监视器（任务继续）":"收进菜单栏"
            b.isEnabled=true
            let face=TrafficFace(frame:b.bounds)
            face.close=i==0
            face.autoresizingMask=[.width,.height]
            b.addSubview(face)
            b.setAccessibilityLabel(i==0 ? "关闭窗口":"最小化到菜单栏")
            board.addSubview(b);controls.append(b)
        }
    }
    @objc func closeWindow(){auraPanel.close()}
    @objc func minimize(){
        if item==nil {
            item=NSStatusBar.system.statusItem(withLength:NSStatusItem.variableLength)
            item?.button?.target=self
            item?.button?.action = #selector(restore)
        }
        guard item?.button != nil else{return}
        last="";refresh()
        auraPanel.orderOut(nil)
    }
    @objc func restore(){
        auraPanel.orderFrontRegardless()
        if let current=item {NSStatusBar.system.removeStatusItem(current)}
        item=nil;idle=false
    }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool)->Bool {
        if !flag {restore()}
        return false
    }
    func refresh(){
        guard let button=item?.button else{return}
        let s=board.snap, ids=s.busy, vals=s.amounts(gross:board.gross)
        let total=vals.compactMap{$0}.reduce(0,+)
        if s.resting || (ids.isEmpty && total==0) {
            let label=(s.status=="已结束" ? "本轮已结束 · "+compact(total)+" tk":"等待协作")+" · 点击恢复窗口"
            if last==label{return}
            last=label;button.toolTip=label;button.setAccessibilityLabel(label)
            idle=true
            advance(ProcessInfo.processInfo.systemUptime)
            return
        }
        idle=false
        let tooltip=ids.map{ i in
            roles[i]+" · "+s.states[i]+"   "+(vals[i].map(String.init) ?? "待回报")
        }.joined(separator:"\n")+"\n"+(board.gross ? "含缓存":"扣除已知缓存")+" · 点击恢复窗口"
        let key=tooltip+String(total)
        if key==last{return}
        last=key
        button.toolTip=tooltip
        button.setAccessibilityLabel(tooltip)
        let pairs=ids.map{ ($0,share(vals[$0],total)) }
        let suffix=compact(total)
        let attrs:[NSAttributedString.Key:Any]=[.font:NSFont.monospacedDigitSystemFont(ofSize:12,weight:.medium),.foregroundColor:NSColor.black]
        let w=pairs.reduce(CGFloat(0)){ $0+26+$1.1.size(withAttributes:attrs).width } + suffix.size(withAttributes:attrs).width
        let marks=marks
        let img=NSImage(size:NSSize(width:ceil(w),height:18),flipped:true){_ in
            var x:CGFloat=0
            for (i,p) in pairs {
                marks[i].draw(in:NSRect(x:x,y:1,width:16,height:16),from:.zero,operation:.sourceOver,fraction:1,respectFlipped:true,hints:nil)
                x+=19
                p.draw(at:NSPoint(x:x,y:1.5),withAttributes:attrs)
                x+=p.size(withAttributes:attrs).width+7
            }
            suffix.draw(at:NSPoint(x:x,y:1.5),withAttributes:attrs)
            return true
        }
        img.isTemplate=true
        button.image=img
    }
}
