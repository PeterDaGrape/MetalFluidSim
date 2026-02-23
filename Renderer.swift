//
//  Renderer.swift
//  fluid_sim
//
//  Created by Peter Vine on 23/12/2025.
//
import MetalKit
import simd
import SwiftUI

let timeFPSupdate: Double = 1.0

func makePipelineDescriptor(device: MTLDevice, library: MTLLibrary?, vertexFunction: String, fragmentFunction: String) -> MTLRenderPipelineDescriptor {
    let pipelineDescriptor = MTLRenderPipelineDescriptor()
    pipelineDescriptor.vertexFunction = library?.makeFunction(name: vertexFunction)
    pipelineDescriptor.fragmentFunction = library?.makeFunction(name: fragmentFunction)
    pipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
    return pipelineDescriptor
}

class Renderer: NSObject, MTKViewDelegate {
    
    @ObservedObject var simulation: Simulation
    
    var frameCount = 0
    var lastFPSUpdate: Double = 0
    var lastFrameTime: CFTimeInterval = 0
    
    var parent: MetalView
    let vertexBuffer: MTLBuffer
    let sharedBuffer: MTLBuffer

    
    var targetHeight = 0;
    var targetWidth = 0;
    
    var metalDevice: MTLDevice!
    
    let unsignedPipelineDescriptor: MTLRenderPipelineDescriptor
    let unsignedPipelineState: MTLRenderPipelineState
    
    let signedPipelineDescriptor: MTLRenderPipelineDescriptor
    let signedPipelineState: MTLRenderPipelineState
    
    let arrowPipelineDescriptor: MTLRenderPipelineDescriptor
    let arrowPipelineState: MTLRenderPipelineState
    
    
    var pipelineState: MTLRenderPipelineState!
    
    let metalCommandQueue: MTLCommandQueue!
    
    var vertices = [
        Vertex(position: [-1, -1], textureCoord: [0, 1]),
        Vertex(position: [1, -1], textureCoord: [1, 1]),
        Vertex(position: [-1, 1], textureCoord: [0, 0]),
        Vertex(position: [1, 1], textureCoord: [1, 0])
    ]
    
    init(_ parent: MetalView, simulation: Simulation) {
        self.parent = parent
        
        
       
        if let metalDevice = MTLCreateSystemDefaultDevice() {
            self.metalDevice = metalDevice
        } else {
            fatalError("Metal is not supported on this device")
        }
        
        let library = metalDevice.makeDefaultLibrary()
        
    
        self.simulation = simulation

        simulation.start(device: metalDevice, library: library!)
        
        // Pipeline for unsigned textures
        unsignedPipelineDescriptor = makePipelineDescriptor(device: metalDevice, library: library, vertexFunction: "vertexShader", fragmentFunction: "fragmentShader")

        do {
            try unsignedPipelineState = metalDevice.makeRenderPipelineState(descriptor: unsignedPipelineDescriptor)
        } catch {
            fatalError("Something went wrong creating pipeline state")
        }
        
        
        // Pipeline for signed textures
        signedPipelineDescriptor = makePipelineDescriptor(device: metalDevice, library: library, vertexFunction: "vertexShader", fragmentFunction: "signedFragmentShader")

        do {
            try signedPipelineState = metalDevice.makeRenderPipelineState(descriptor: signedPipelineDescriptor)
        } catch {
            fatalError("Something went wrong creating pipeline state")
        }
        
        
        
        arrowPipelineDescriptor = makePipelineDescriptor(device: metalDevice, library: library, vertexFunction: "arrowVertexShader", fragmentFunction: "arrowFragmentShader")

        
        arrowPipelineDescriptor.colorAttachments[0].pixelFormat = .bgra8Unorm
        // Enable standard alpha blending
        arrowPipelineDescriptor.colorAttachments[0].isBlendingEnabled = true
        arrowPipelineDescriptor.colorAttachments[0].rgbBlendOperation = .add
        arrowPipelineDescriptor.colorAttachments[0].sourceRGBBlendFactor = .sourceAlpha
        arrowPipelineDescriptor.colorAttachments[0].destinationRGBBlendFactor = .oneMinusSourceAlpha
        
        
        do {
            try arrowPipelineState = metalDevice.makeRenderPipelineState(descriptor: arrowPipelineDescriptor)
        } catch {
            fatalError("Something went wrong creating arrow pipeline state")
        }
        
        
        metalCommandQueue = metalDevice.makeCommandQueue()
        
        
        vertexBuffer = metalDevice.makeBuffer(bytes: vertices, length: vertices.count * MemoryLayout<Vertex>.stride, options: [])!
        
        sharedBuffer = metalDevice.makeBuffer(length: MemoryLayout<ShaderShared>.stride, options: .storageModeShared)!


    }
    
    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {
        
        simulation.setTargetSize(targetWidth: Int(size.width), targetHeight: Int(size.height))
    }
    
    

    
    func draw(in view: MTKView) {
        
        guard let drawable = view.currentDrawable else {
            return
        }
        
        let commandBuffer = metalCommandQueue?.makeCommandBuffer()
        let renderPassDescriptor = view.currentRenderPassDescriptor

        renderPassDescriptor?.colorAttachments[0].clearColor = MTLClearColor(red:0, green:0.5, blue:0.5, alpha:1.0)
        renderPassDescriptor?.colorAttachments[0].loadAction = .clear
        renderPassDescriptor?.colorAttachments[0].storeAction = .store
        

        
        let currentTime: Double = CACurrentMediaTime()
    
        let dt: Double = currentTime - lastFrameTime
        lastFrameTime = currentTime
        
        
        simulation.shared.shaderShared.dt = Float(dt)
        
        if (currentTime - lastFPSUpdate > timeFPSupdate) {
            parent.simulation.shared.FPS = Int(Double(frameCount) / (currentTime - lastFPSUpdate))
            lastFPSUpdate = currentTime
            frameCount = 0
        }
        frameCount += 1
        
        simulation.update(commandBuffer: commandBuffer!)
        
        

        let encoder = commandBuffer?.makeRenderCommandEncoder(
            descriptor: renderPassDescriptor!
        )!

        
        
        if simulation.getIsSignedTexture() {
            pipelineState = signedPipelineState
        } else {
            pipelineState = unsignedPipelineState
        }
        
        
        encoder?.setRenderPipelineState(pipelineState)
        
        let sharedBufferPointer = sharedBuffer.contents().assumingMemoryBound(to: ShaderShared.self)
        sharedBufferPointer.pointee = simulation.shared.shaderShared
        
        encoder?.setVertexBuffer(vertexBuffer, offset: 0, index: 0)
        encoder?.setVertexBuffer(sharedBuffer, offset: 0, index: 1)
        
        
        encoder?.setFragmentTexture(simulation.getTexture(), index: 0)

        
        encoder?.drawPrimitives(
            type: .triangleStrip,
            vertexStart: 0,
            vertexCount: 4
        )
        
        
        if (simulation.shared.showLines) {
            encoder?.setVertexTexture(simulation.solver.velocity.read, index: 0)
            
            encoder?.setRenderPipelineState(arrowPipelineState)
            
            let multiplier: Float = pow(2, simulation.shared.lineGridRes)
            
            var gridSize = vector_uint2(UInt32(Float(simulation.targetWidth) * multiplier), UInt32(Float(simulation.targetHeight) * multiplier))
            encoder?.setVertexBytes(&gridSize, length: MemoryLayout<vector_uint2>.stride, index: 2)
            
            
            // 3 Vertices in the arrow
            encoder?.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3, instanceCount: (simulation.width * simulation.height))
        }
            
        encoder?.endEncoding()
        
        
        commandBuffer?.present(drawable)
        commandBuffer?.commit()
        
    }
    
}
