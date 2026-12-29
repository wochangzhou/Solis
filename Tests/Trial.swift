import Cocoa
// A single ALS-input test. All protection, LUT and EDR paths remain live.
@MainActor final class Trial {
    let start=ProcessInfo.processInfo.systemUptime
    let original:LUT
    let id:ID
    let slider=reading("DisplayServicesBrightness")
    var stage="corner"
    var activated:Double?
    var peak=1.0, samples=0
    var live=false
    init?(){
        guard let (screen,i)=panel(),let lut=LUT.read(i),eligiblePanel() == .sdr600,reading("AggregatedLux")<5000 else{return nil}
        original=lut;id=i
        print("P3",i,"capacity",lut.r.count,"potential",screen.maximumPotentialExtendedDynamicRangeColorComponentValue,"reference",screen.maximumReferenceExtendedDynamicRangeColorComponentValue,"slider",slider)
        print("sec,input,ALS,trigger,EDR,gain,LUTpeak,SDRrequest,slider,visible")
    }
    func input(_ now:Double,_ ambient:Double)->Double{
        let t=now-start
        if t<0.1 {return 5000}; if t>=20 {live=true;return ambient}
        return min(8000,5000+t*375,5000+max(0,19-t)*750)
    }
    func record(_ c:Controller,_ lux:Double,_ ambient:Double){
        let now=ProcessInfo.processInfo.systemUptime
        let e=c.engine
        guard let (screen,i)=panel(),i==id,let lut=LUT.read(id) else{finish(c,false);return}
        let h=screen.maximumExtendedDynamicRangeColorComponentValue
        let pos=reading("DisplayServicesBrightness")
        if let w=e.window {
            if activated==nil {activated=now}
            let age=now-activated!
            if age>3 && h<1.76 && stage=="corner" {
                w.setFrameOrigin(NSPoint(x:screen.frame.minX+48,y:screen.frame.maxY-8))
                stage="inset"
            } else if age>6 && h<1.76 && stage=="inset" {
                w.setFrame(NSRect(x:screen.frame.minX+48,y:screen.frame.maxY-26,width:16,height:16),display:true)
                stage="16pt"
            }
        }
        let visible=e.window?.occlusionState.contains(.visible) == true
        print(String(format:"%.3f,%.1f,%.1f,%@,%.4f,%.5f,%.7f,%.3f,%.6f,%d",now-start,lux,ambient,e.window==nil ? "off":stage,h,e.gain,lut.peak,reading("DisplayNitsKey"),pos,visible ? 1:0))
        fflush(stdout)
        peak=max(peak,e.gain)
        if live && e.window==nil && !e.hasSession {samples+=1}
        if samples>=2 {finish(c,peak>1.01 && abs(pos-slider)<0.003 && !c.blocked && c.timer?.isValid==true)}
    }
    func finish(_ c:Controller,_ success:Bool){
        c.timer?.invalidate()
        Task { @MainActor in
            let stopped = await c.engine.stop()
            let diff=LUT.read(id)?.diff(original) ?? [.infinity]
            print("END",peak,"RGB",diff,"live ALS polls",samples,"auto",reading("DisplayBrightnessAuto"),"slider",reading("DisplayServicesBrightness"))
            exit(success && stopped && diff.max()==0 ? 0:5)
        }
    }
}
