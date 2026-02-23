//
//  BoundarySolver.swift
//  FluidSim
//
//  Created by Peter Vine on 06/01/2026.
//

import Foundation
import Metal


class BoundarySolver {
    
    
    var device: MTLDevice!
    var computePipeline: MTLComputePipelineState!

    
    init () {

    }
    
    func setup(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
        guard let computeFunction = library.makeFunction(name: "enforceBoundary") else {
            fatalError("Unable to find enforceBoundary function in the Metal library")
        }
        
        do {
            try computePipeline = device.makeComputePipelineState(function: computeFunction)
        } catch {
            fatalError("Failed to make compute pipeline state")
        }
        

    }

    func compute(commandBuffer: MTLCommandBuffer, boundary: Boundary, appliedTo: MTLTexture, scale: Float) {
        
        

        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return
        }

        encoder.setComputePipelineState(computePipeline!)
        
        
        let width = appliedTo.width
        let height = appliedTo.height
        
        
        encoder.setTexture(boundary.getTexture(), index: 0)
        encoder.setTexture(appliedTo, index: 1)

        
        var scaleMut = scale
        encoder.setBytes(&scaleMut, length: MemoryLayout<Float>.stride, index: 0)
        
        
        
        let threadsPerThreadgroup = MTLSize(width: 16, height: 16, depth: 1)
        
        // 2. Define total threads based on image size
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)

        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerThreadgroup)
        
        encoder.endEncoding()

        
        
    }
    
 
}
