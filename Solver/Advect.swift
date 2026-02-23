//
//  Advection.swift
//  FluidSim
//
//  Created by Peter Vine on 02/01/2026.
//


import Metal
class Advect {
    
    
    var device: MTLDevice!
    var computePipeline: MTLComputePipelineState!

    var sharedBuffer: MTLBuffer!

    
    init () {

        
    }
    
    func setup(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
        guard let computeFunction = library.makeFunction(name: "advect") else {
            fatalError("Unable to find advect function in the Metal library")
        }
        
        do {
            try computePipeline = device.makeComputePipelineState(function: computeFunction)
        } catch {
            fatalError("Failed to make compute pipeline state")
        }
        
        sharedBuffer = device.makeBuffer(length: MemoryLayout<ShaderShared>.stride, options: .storageModeShared)!
        
    }
    
    func compute(commandBuffer: MTLCommandBuffer, readTexture: MTLTexture, writeTexture: MTLTexture, velocity: MTLTexture, shared: Shared) {

        
        let width = readTexture.width
        let height = readTexture.height
        
        
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return
        }

        encoder.setComputePipelineState(computePipeline!)
        
        encoder.setTexture(velocity, index: 0)
        encoder.setTexture(readTexture, index: 1)
        encoder.setTexture(writeTexture, index: 2)

        
        let sharedBufferPointer = sharedBuffer.contents().assumingMemoryBound(to: ShaderShared.self)
        sharedBufferPointer.pointee = shared.shaderShared
        
        encoder.setBuffer(sharedBuffer, offset: 0, index: 0)
     
        // 1. Use a 2D threadgroup shape (16x16)
        // This makes neighbor lookups much faster (Cache Locality)
        let threadsPerThreadgroup = MTLSize(width: 16, height: 16, depth: 1)
        
        // 2. Define total threads based on image size
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)
        
        // 3. Use dispatchThreads (NOT dispatchThreadgroups)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerThreadgroup)

        encoder.endEncoding()
    }
    
    
}
