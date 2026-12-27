import Cocoa
typealias ID = CGDirectDisplayID
func panel() -> (NSScreen, ID)? {
    for s in NSScreen.screens {
        if let n = s.deviceDescription[.init("NSScreenNumber")] as? NSNumber,
           CGDisplayIsBuiltin(n.uint32Value) != 0, CGDisplayIsInMirrorSet(n.uint32Value) == 0,
           s.maximumPotentialExtendedDynamicRangeColorComponentValue > 1 {return (s,n.uint32Value)}
    }
    return nil
}
struct LUT {
    var r,g,b: [Float]
    static func read(_ id: ID) -> LUT? {
        let n=CGDisplayGammaTableCapacity(id)
        guard n>1,n<=65536 else{return nil}
        var r=[Float](repeating:0,count:Int(n)),g=r,b=r,count:UInt32=0
        guard CGGetDisplayTransferByTable(id,n,&r,&g,&b,&count) == .success,count>1,count<=n else{return nil}
        let k=Int(count)
        let result=LUT(r:Array(r.prefix(k)),g:Array(g.prefix(k)),b:Array(b.prefix(k)))
        return result.channels.allSatisfy{$0.allSatisfy{$0.isFinite}} ? result:nil
    }
    var channels:[[Float]] {[r,g,b]}
    var peak:Float {channels.compactMap{$0.max()}.max() ?? 0}
    func diff(_ other:LUT) -> [Float] {
        zip(channels,other.channels).map {a,b in
            a.count == b.count ? zip(a,b).reduce(Float.zero){max($0,abs($1.0-$1.1))} : .infinity
        }
    }
    func scaled(_ k:Float) -> LUT {LUT(r:r.map{$0*k},g:g.map{$0*k},b:b.map{$0*k})}
    func write(_ id:ID, boost:Bool=false) -> Bool {
        if boost && r.count>256 {
            // Full-capacity writes clipped at unity on 26C91. Only resample the boosted copy.
            let reduced=channels.map { row in (0..<256).map { i -> Float in
                let x=Float(i)*Float(row.count-1)/255
                let j=min(Int(x),row.count-2)
                return row[j]+(row[j+1]-row[j])*(x-Float(j))
            }}
            var a=reduced[0],c=reduced[1],d=reduced[2]
            return CGSetDisplayTransferByTable(id,256,&a,&c,&d) == .success
        }
        var a=r,c=g,d=b
        return CGSetDisplayTransferByTable(id,UInt32(a.count),&a,&c,&d) == .success
    }
}
final class Engine {
    var base:LUT?
    var last:LUT?
    var id:ID=0
    var window:NSWindow?
    var gain=1.0
    private(set) var tuning = Tuning()
    var conflict=false
    func begin() -> Bool {
        guard base == nil,let (screen,i)=panel(),let lut=LUT.read(i),lut.peak>0.1,lut.peak<=1.003 else{return false}
        let config=Tuning.current
        guard let trigger=Trigger.makeTrigger(on:screen,builtIn:true,value:config.trigger) else{return false}
        id=i; base=lut; conflict=false; tuning=config; window=trigger
        return true
    }
    func set(_ requested:Double) -> Bool {
        guard let (screen,i)=panel(),i==id,let lut=base,let current=LUT.read(i) else{return false}
        guard current.diff(last ?? lut).max()! < 0.0001 else {conflict=true;return false}
        let cap=tuning.safety*screen.maximumExtendedDynamicRangeColorComponentValue
        let g=max(1,min(cap,requested,5.0/3))
        if abs(g-gain)<0.0001 {return true}
        let output=lut.scaled(Float(pow(g,1.0 / tuning.gamma)))
        guard output.write(i,boost:g>1) else{return false}
        last=output
        guard let back=LUT.read(i) else{return false}
        last=back
        guard back.diff(output).max()! < 0.003 else{return false}
        gain=g
        return true
    }
    @discardableResult func stop() -> Bool {
        window?.orderOut(nil);window=nil
        guard let original=base else{return true}
        if let written=last {
            guard let actual=LUT.read(id) else{return false}
            if actual.diff(original).max()! > 0 {
                guard actual.diff(written).max()! < 0.0001 else {
                    conflict=true;last=nil;base=nil;gain=1;return false
                }
                guard original.write(id),let restored=LUT.read(id),restored.diff(original).max()! < 0.0001 else{return false}
            }
        }
        base=nil;last=nil;gain=1
        return !conflict
    }
}
