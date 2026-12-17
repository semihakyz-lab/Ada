import Metal
import QuartzCore

final class WeatherMetal {
    typealias V=SIMD4<Float>
    struct Input {
        let scene:V, air:V, mouse:V
        let intensity:Float
        let ridges:[V]
        let surfaces:[SkySurface]
    }
    let layer=CAMetalLayer()
    private let device:MTLDevice
    private let work=DispatchQueue(label:"ada.weather.metal",qos:.userInteractive)
    private let slots=DispatchSemaphore(value:2)
    private var queue:MTLCommandQueue?
    private var integrate:MTLComputePipelineState?
    private var ridge:MTLRenderPipelineState?
    private var draw:MTLRenderPipelineState?
    private var particles:MTLBuffer?,mesh:MTLBuffer?
    private var vertices=0,previous=0
    private var budget:Float=1
    private let capacity=200000
    var impact:(([(Int,CGFloat)])->Void)?
    init?(size:CGSize,snow:Bool,ready:@escaping(Bool)->Void){
        guard let d=MTLCreateSystemDefaultDevice() else{return nil}
        device=d;layer.device=d;layer.isOpaque=false;layer.frame=CGRect(origin:.zero,size:size)
        layer.drawableSize=size;layer.pixelFormat = .bgra8Unorm
        layer.backgroundColor=nil;layer.framebufferOnly=true
        work.async { [weak self] in
            guard let self=self else{return}
            let ok=self.prepare(snow)
            DispatchQueue.main.async {ready(ok)}
        }
    }
    private func prepare(_ snow:Bool)->Bool {
        do {
            let lib=try device.makeLibrary(source:WeatherShader.source,options:nil)
            guard let kernel=lib.makeFunction(name:"integrate") else{return false}
            integrate=try device.makeComputePipelineState(function:kernel)
            let p=MTLRenderPipelineDescriptor()
            p.vertexFunction=lib.makeFunction(name:"crystal")
            p.fragmentFunction=lib.makeFunction(name:"frost")
            let target=p.colorAttachments[0]!
            target.pixelFormat = .bgra8Unorm;target.isBlendingEnabled=true
            target.sourceRGBBlendFactor = .one;target.sourceAlphaBlendFactor = .one
            target.destinationRGBBlendFactor = .oneMinusSourceAlpha
            target.destinationAlphaBlendFactor = .oneMinusSourceAlpha
            draw=try device.makeRenderPipelineState(descriptor:p)
            p.vertexFunction=lib.makeFunction(name:"ridge")
            ridge=try device.makeRenderPipelineState(descriptor:p)
            queue=device.makeCommandQueue()
            let shape=SkyMesh.make(snow:snow).data
            vertices=shape.count/2
            mesh=device.makeBuffer(bytes:shape,length:shape.count*16)
            particles=device.makeBuffer(length:capacity*32,options:.storageModePrivate)
            return mesh != nil && particles != nil && queue != nil
        } catch {NSLog("Ada Metal: %@",String(describing:error));return false}
    }
    func submit(_ input:Input){
        guard slots.wait(timeout:.now()) == .success else{return}
        work.async { [self] in autoreleasepool { encode(input) } }
    }
    private func encode(_ input:Input){
        var submitted=false
        defer {if !submitted {slots.signal()}}
        let intensity=input.intensity
        let base=max(400,input.scene.x*input.scene.y/2150)
        let desired=min(Float(capacity),base*(0.28+intensity*1.8+pow(max(0,intensity-0.85)/0.15,4)*48))
        let count=max(32,Int(desired*budget))
        let frame=[input.scene,input.air,input.mouse,V(Float(previous),min(1,2.5*base/Float(count)),base*(0.28+intensity*1.8),0)]
        var rects=[V]()
        rects.reserveCapacity(2*input.surfaces.count)
        for item in input.surfaces {rects.append(item.span);rects.append(item.ends)}
        if rects.isEmpty {rects.append(.zero)}
        guard let c=integrate,let r=draw,let drawable=layer.nextDrawable(),
              let cb=queue?.makeCommandBuffer(),let surface=device.makeBuffer(bytes:rects,length:rects.count*16),
              let hits=device.makeBuffer(length:257*16,options:.storageModeShared),
              let enc=cb.makeComputeCommandEncoder() else{return}
        hits.contents().storeBytes(of:UInt32(0),as:UInt32.self)
        enc.setComputePipelineState(c);enc.setBuffer(particles,offset:0,index:0)
        frame.withUnsafeBytes{enc.setBytes($0.baseAddress!,length:64,index:1)}
        enc.setBuffer(surface,offset:0,index:2);enc.setBuffer(hits,offset:0,index:3)
        enc.dispatchThreads(MTLSize(width:count,height:1,depth:1),threadsPerThreadgroup:MTLSize(width:c.threadExecutionWidth,height:1,depth:1))
        enc.endEncoding()
        let pass=MTLRenderPassDescriptor()
        let t=pass.colorAttachments[0]!
        t.texture=drawable.texture;t.loadAction = .clear;t.storeAction = .store
        t.clearColor=MTLClearColorMake(0,0,0,0)
        guard let render=cb.makeRenderCommandEncoder(descriptor:pass) else{return}
        render.setRenderPipelineState(r)
        render.setVertexBuffer(mesh,offset:0,index:0);render.setVertexBuffer(particles,offset:0,index:1)
        frame.withUnsafeBytes{render.setVertexBytes($0.baseAddress!,length:64,index:2)}
        render.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:vertices,instanceCount:count)
        if !input.ridges.isEmpty,let pipeline=ridge,
           let buffer=device.makeBuffer(bytes:input.ridges,length:input.ridges.count*16) {
            render.setRenderPipelineState(pipeline)
            render.setVertexBuffer(buffer,offset:0,index:0)
            render.drawPrimitives(type:.triangle,vertexStart:0,vertexCount:30,instanceCount:input.ridges.count/2)
        }
        render.endEncoding()
        let spans=input.surfaces
        cb.addCompletedHandler { [self] command in
            defer {slots.signal()}
            let duration=command.gpuEndTime-command.gpuStartTime
            work.async { [self] in
                if duration>0.014 {budget=max(0.01,budget*0.76)}
                else if duration>0 && duration<0.007 {budget=min(1,budget*1.025)}
            }
            guard command.status == .completed else{return}
            let ptr=hits.contents()
            let n=min(256,Int(ptr.load(as:UInt32.self)))
            if n==0 {return}
            let impacts:[(Int,CGFloat)]=(1...n).compactMap { k in
                let v=ptr.load(fromByteOffset:k*16,as:V.self)
                guard spans.indices.contains(Int(v.z)) else{return nil}
                return (spans[Int(v.z)].id,CGFloat(v.x))
            }
            DispatchQueue.main.async { [weak self] in self?.impact?(impacts) }
        }
        previous=count;submitted=true;cb.present(drawable);cb.commit()
    }
}
