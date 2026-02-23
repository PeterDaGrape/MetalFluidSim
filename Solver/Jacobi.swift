//
//  Jacobi.swift
//  FluidSim
//
//  Created by Peter Vine on 05/01/2026.
//

import Metal

class Jacobi {
    
    var device: MTLDevice!
    var computePipeline: MTLComputePipelineState!

    var sharedBuffer: MTLBuffer!
    
    var boundarySolver: BoundarySolver

    init (boundarySolver: BoundarySolver) {
        self.boundarySolver = boundarySolver
    }
    
    func setup(device: MTLDevice, library: MTLLibrary) {
        boundarySolver.setup(device: device, library: library)

        
        self.device = device
        
        guard let computeFunction = library.makeFunction(name: "computeJacobi") else {
            fatalError("Unable to find computeJacobi function in the Metal library")
        }
        
        do {
            try computePipeline = device.makeComputePipelineState(function: computeFunction)
        } catch {
            fatalError("Failed to make compute pipeline state")
        }
        
        sharedBuffer = device.makeBuffer(length: MemoryLayout<ShaderShared>.stride, options: .storageModeShared)!
        
    }
    
    
    func step(commandBuffer: MTLCommandBuffer, pressureRead: MTLTexture, divergenceRead: MTLTexture, pressureWrite: MTLTexture, shared: Shared) {
        
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return
        }

        encoder.setComputePipelineState(computePipeline!)
        
        
        let width = pressureRead.width
        let height = pressureRead.height
        
        
        encoder.setTexture(pressureRead, index: 0)
        encoder.setTexture(divergenceRead, index: 1)
        encoder.setTexture(pressureWrite, index: 2)

        
        let sharedBufferPointer = sharedBuffer.contents().assumingMemoryBound(to: ShaderShared.self)
        sharedBufferPointer.pointee = shared.shaderShared
        
        encoder.setBuffer(sharedBuffer, offset: 0, index: 0)
        
        let threadsPerThreadgroup = MTLSize(width: 16, height: 16, depth: 1)
        
        // 2. Define total threads based on image size
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)
        
        
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerThreadgroup)
        
        encoder.endEncoding()


    }
    
    func compute(commandBuffer: MTLCommandBuffer, pressure: Pressure, velDivergence: VelDivergence, boundary: Boundary, shared: Shared) {
        

        
        for _ in 0 ..< Int(shared.jacobiIters) {
            step(commandBuffer: commandBuffer, pressureRead: pressure.read!, divergenceRead: velDivergence.read!, pressureWrite: pressure.write!, shared: shared)
            boundarySolver.compute(commandBuffer: commandBuffer, boundary: boundary, appliedTo: pressure.write!, scale: 1.0)
            pressure.swap()

        }
        

        
        
    }
}
