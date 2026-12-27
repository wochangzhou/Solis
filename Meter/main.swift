import Cocoa
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
guard let (screen,id)=panel(),let base=LUT.read(id),base.peak<=1.003 else {exit(2)}
let panelWindow=NSPanel(contentRect:NSRect(x:screen.visibleFrame.maxX-354,y:screen.visibleFrame.maxY-85,width:340,height:73),styleMask:[.nonactivatingPanel,.titled,.closable,.utilityWindow],backing:.buffered,defer:false)
panelWindow.title="Solis · HDR 只读监测（10 分钟）"
panelWindow.level = .floating
panelWindow.hidesOnDeactivate=false
panelWindow.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary]
panelWindow.isReleasedWhenClosed=false
panelWindow.isMovableByWindowBackground=true
let label=NSTextField(labelWithString:"")
label.frame=NSRect(x:10,y:2,width:320,height:66)
label.font = .monospacedDigitSystemFont(ofSize:13,weight:.medium)
label.maximumNumberOfLines=3
panelWindow.contentView?.addSubview(label)
let file=URL(fileURLWithPath:NSHomeDirectory()).appendingPathComponent("Library/Logs/SolisMeter.csv")
try "time,lux,request,physical,LUTfactor,gain,estWhite,EDR,relativeMargin,deltaLUT\n".write(to:file,atomically:true,encoding:.utf8)
let log=try FileHandle(forWritingTo:file)
log.seekToEndOfFile()
let start=Date()
var peak=0.0
let observer=NotificationCenter.default.addObserver(forName:NSWindow.willCloseNotification,object:panelWindow,queue:.main){_ in app.terminate(nil)}
panelWindow.orderFrontRegardless()
let timer=Timer.scheduledTimer(withTimeInterval:0.25,repeats:true){_ in
 if Date().timeIntervalSince(start)>600 { app.terminate(nil);return }
 guard let (s,i)=panel(),i==id,let lut=LUT.read(id) else {label.stringValue="内屏不可用";return}
 let lux=reading("AggregatedLux"), n=reading("DisplayNitsKey"),physical=reading("NitsPhysical")
 let k=Double(lut.peak/base.peak), gain=Curve.gain(tableFactor:k), h=s.maximumExtendedDynamicRangeColorComponentValue
 let white=physical*gain
 if white.isFinite && k>1.001 {peak=max(peak,white)}
 let err=lut.diff(base).max()!
 label.stringValue=String(format:"%.0f lux   ·   SDR 估算 %.0f nit   ·   峰值 %.0f\n背光 %.0f nit   ×   %.3f    EDR %.2f×\n余量估算 %.2f×    %@",lux,white,peak,physical,gain,h,h/gain,err==0 ? "原表一致":"LUT 已变化")
 let line=String(format:"%.3f,%.2f,%.3f,%.3f,%.7f,%.5f,%.2f,%.4f,%.4f,%.7f\n",Date().timeIntervalSince1970,lux,n,physical,k,gain,white,h,h/gain,err)
 log.write(Data(line.utf8))
}
app.run()
