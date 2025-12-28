//
//  Renderer.swift
//  fluid_sim
//
//  Created by Peter Vine on 23/12/2025.
//
import MetalKit
import simd

let timeFPSupdate: Double = 1.0

class Renderer: NSObject, MTKViewDelegate {
    
    let simulation: Simulation
    
    var frameCount = 0
    var lastFrameTime: Double
    var lastFPSUpdate: Double = 0
    var framesSinceLastUpdate: Int = 0
    
    var shared: Shared
    var parent: MetalView
    let vertexBuffer: MTLBuffer
    let sharedBuffer: MTLBuffer

    
    var targetHeight = 0;
    var targetWidth = 0;
    
    var metalDevice: MTLDevice!
    
    let pipelineDescriptor: MTLRenderPipelineDescriptor
    let pipelineState: MTLRenderPipelineState
    
    
    let metalCommandQueue: MTLCommandQueue!
    
    var vertices = [
        Vertex(position: [-1, -1], textureCoord: [0, 1]),
        Vertex(position: [1, -1], textureCoord: [1, 1]),
        Vertex(position: [-1, 1], textureCoord: [0, 0]),
        Vertex(position: [1, 1], textureCoord: [1, 0])
    ]
    
    init(_ parent: MetalView, shared: Shared) {
        self.parent = parent
        self.shared = shared
        
        
        lastFrameTime = CACurrentMediaTime()
       
        if let metalDevice = MTLCreateSystemDefaultDevice() {
            self.metalDevice = metalDevice
        } else {
            fatalError("Metal is not supported on this device")
        }
        
        let library = metalDevice.makeDefaultLibrary()

    
        simulation = Simulation(device: metalDevice, library: library, simShared: shared.simShared);

        
        
        pipelineDescriptor = MTLRenderPipelineDescriptor()
        pipelineDescriptor.vertexFunction = library?.makeFunction(name: "vertexShader")
        pipelineDescriptor.fragmentFunction = library?.makeFunction(name: "fragmentShader")
        pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        
        
        do {
            try pipelineState = metalDevice.makeRenderPipelineState(descriptor: pipelineDescriptor)
        } catch {
            fatalError("Something went wrong creating pipeline state")
        }
        
        metalCommandQueue = metalDevice.makeCommandQueue()
        
        
        vertexBuffer = metalDevice.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Vertex>.stride, options: [])!
        
        sharedBuffer = metalDevice.makeBuffer(length: MemoryLayout<ShaderShared>.stride, options: .storageModeShared)!


    }
    
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        
        
        
        let width  = Int(size.width)
        let height = Int(size.height)
        
        targetWidth = width
        targetHeight = height
        
        
        if simulation.width == 0 {
            rescale(downscale: Int(shared.simShared.downscale))
        }
    }
    
    func rescale(downscale: Int) {
        simulation.resize(width: targetWidth / Int(downscale), height: targetHeight / Int(downscale))
    }
    
    
    func encodeRenderPass(
        commandBuffer: MTLCommandBuffer,
        renderPass: MTLRenderPassDescriptor,
        drawable: MTLDrawable,
        texture: MTLTexture
    ) {
        let encoder = commandBuffer.makeRenderCommandEncoder(
            descriptor: renderPass
        )!

        encoder.setRenderPipelineState(pipelineState)
        
        let sharedBufferPointer = sharedBuffer.contents().assumingMemoryBound(to: ShaderShared.self)
        sharedBufferPointer.pointee = shared.shaderShared
        
        encoder.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder.setVertexBuffer(sharedBuffer, offset: 0, index: 1)
        
        encoder.setFragmentTexture(texture, index: 0)

        encoder.drawPrimitives(
            type: .triangleStrip,
            vertexStart: 0,
            vertexCount: 4
        )

        encoder.endEncoding()
    }
    
    func draw(in view: MTKView) {
        
        guard let drawable = view.currentDrawable else {
            return
        }
        
        if (shared.restart) {
            print("Restarting simulation")
            rescale(downscale: Int(shared.simShared.downscale))
            
            parent.shared.restart = false
            shared.restart = false
            return
        }
        
        

        let commandBuffer = metalCommandQueue?.makeCommandBuffer()
        let renderPassDescriptor = view.currentRenderPassDescriptor

        renderPassDescriptor?.colorAttachments[0].clearColor = MTLClearColor(red:0, green:0.5, blue:0.5, alpha:1.0)
        renderPassDescriptor?.colorAttachments[0].loadAction = .clear
        renderPassDescriptor?.colorAttachments[0].storeAction = .store
        

        
        let currentTime: Double = CACurrentMediaTime()
    
        let dt = currentTime - lastFrameTime
        parent.shared.simShared.dt = Float(dt)
        lastFrameTime = currentTime

        if (currentTime - lastFPSUpdate > timeFPSupdate) {
            parent.shared.FPS = Int(Double(frameCount) / (currentTime - lastFPSUpdate))
            lastFPSUpdate = currentTime
            frameCount = 0
        }
        frameCount += 1
        
        
        if (shared.step) {
            parent.shared.step = false
            simulation.encode(commandBuffer: commandBuffer!)
        }
        
        
        if (!shared.paused) {
            if framesSinceLastUpdate > Int(shared.framesPerUpdate) {
                simulation.encode(commandBuffer: commandBuffer!)
                framesSinceLastUpdate = 0
            }
            framesSinceLastUpdate += 1
        }

        
        encodeRenderPass(commandBuffer: commandBuffer!, renderPass: renderPassDescriptor!, drawable: drawable, texture: simulation.texture!)
        
        commandBuffer?.present(drawable)
        commandBuffer?.commit()
        
    }
}
