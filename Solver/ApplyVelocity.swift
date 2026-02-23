//
//  ApplyVelocity.swift
//  FluidSim
//
//  Created by Peter Vine on 06/01/2026.
//

import Metal

class ApplyVelocity {
    
    var device: MTLDevice!
    var computePipeline: MTLComputePipelineState!

    var sharedBuffer: MTLBuffer!

    
    init () {

        
    }
    
    func setup(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
        guard let computeFunction = library.makeFunction(name: "updateVelocityWithPressure") else {
            fatalError("Unable to find updateVelocityWithPressure function in the Metal library")
        }
        
        do {
            try computePipeline = device.makeComputePipelineState(function: computeFunction)
        } catch {
            fatalError("Failed to make compute pipeline state")
        }
        
        sharedBuffer = device.makeBuffer(length: MemoryLayout<ShaderShared>.stride, options: .storageModeShared)!
        
    }
    
    func compute(commandBuffer: MTLCommandBuffer, velocity: Velocity, pressure: Pressure, shared: Shared) {

        
        let width = velocity.read!.width
        let height = velocity.read!.height
        
        
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return
        }

        encoder.setComputePipelineState(computePipeline!)
        
        encoder.setTexture(velocity.read, index: 0)
        encoder.setTexture(pressure.write, index: 1)
        encoder.setTexture(velocity.write, index: 2)

        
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
