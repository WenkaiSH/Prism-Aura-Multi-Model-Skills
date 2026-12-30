import Cocoa
struct Candidate: Codable {var provider:String;var model:String;var name:String;var logo:String}
struct Options: Codable {var current:[Candidate];var available:[Candidate];var offline:[String]}
func selectModels() throws {
    let opts=try JSONDecoder().decode(Options.self,from:FileHandle.standardInput.readDataToEndOfFile())
    let list=opts.current+opts.available.filter{ entry in !opts.current.contains{$0.provider==entry.provider && $0.model==entry.model} }
    let alert=NSAlert()
    alert.messageText="Prism Aura · 协作模型"
    alert.informativeText="主模型 Codex 固定。最多选择四个协作者，留空可移除。新增模型会收到一次简短连通测试，可能消耗额度。"+(opts.offline.isEmpty ? "":"\n未连接："+opts.offline.joined(separator:"、"))
    let view=NSView(frame:NSRect(x:0,y:0,width:440,height:190))
    var fields=[NSPopUpButton]()
    for i in 0..<4{
        let b=NSPopUpButton(frame:NSRect(x:0,y:150-i*40,width:440,height:32),pullsDown:false)
        b.addItem(withTitle:"不使用此位置")
        for entry in list {b.menu?.addItem(withTitle:(entry.provider=="local" ? "Ollama":"Cherry")+"  ·  "+entry.model,action:nil,keyEquivalent:"")}
        if i<opts.current.count{b.selectItem(at:i+1)}
        fields.append(b);view.addSubview(b)
    }
    alert.accessoryView=view
    alert.addButton(withTitle:"测试并保存")
    alert.addButton(withTitle:"取消").keyEquivalent="\u{1b}"
    alert.window.level = .floating
    app.activate(ignoringOtherApps:true)
    while true{
        if CommandLine.arguments.contains("--test-cancel"){
            let t=Timer(timeInterval:0.8,repeats:false){_ in app.abortModal()}
            RunLoop.main.add(t,forMode:.modalPanel)
        }
        guard alert.runModal() == .alertFirstButtonReturn else{exit(2)}
        let indices=fields.map{$0.indexOfSelectedItem}.filter{$0>0}
        if Set(indices).count != indices.count{alert.messageText="同一模型只能选择一次";continue}
        var selected=[Candidate]()
        var used=Set(["codex"])
        for j in indices {
            var entry=list[j-1]
            let base=String(entry.name.prefix(11));var suffix=2
            while used.contains(entry.name.lowercased()){entry.name=base+" "+String(suffix);suffix+=1}
            used.insert(entry.name.lowercased());selected.append(entry)
        }
        FileHandle.standardOutput.write(try JSONEncoder().encode(selected));exit(0)
    }
}
