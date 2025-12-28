//
//  Simulation.swift
//  fluid_sim
//
//  Created by Peter Vine on 25/12/2025.
//
import MetalKit
import simd


class Simulation
{
    let simShared: SimulationShared

    
    
    var texture_a: MTLTexture?
    var texture_b: MTLTexture?

    var texture: MTLTexture?
    var next_texture: MTLTexture?
    
    var width: Int = 0
    var height: Int = 0
    
    let device: MTLDevice
    
    
    let computePipeline: MTLComputePipelineState
    
    
    init(device: MTLDevice, library: MTLLibrary?, simShared: SimulationShared) {
        self.simShared = simShared;
        
        
        
        self.device = device
        
        
        guard let computeFunction = library?.makeFunction(name: "calculateCell") else {
            fatalError("Unable to find function compute function in the Metal library")
        }
        
        do {
            try computePipeline = device.makeComputePipelineState(function: computeFunction)
        } catch {
            fatalError("Failed to make compute pipeline state")
        }
        

    }
    

    
    func resize(width: Int, height: Int) {
        guard width > 0, height > 0 else { return }


        self.width = width
        self.height = height

        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba8Unorm,
                                                                         width: width,
                                                                         height: height,
                                                                         mipmapped: false)
        textureDescriptor.usage = [.shaderRead, .shaderWrite]

        // Start texture
        texture_a = device.makeTexture(descriptor: textureDescriptor)!
        
        // Replacing texture
        texture_b = device.makeTexture(descriptor: textureDescriptor)!
        
        texture = texture_a
        next_texture = texture_b
        
        random_init()
        
    }
    
    func clear() {
        var pixelData = [UInt8](repeating: 0, count: width * height * 4)
        let region = MTLRegionMake2D(0, 0, width, height)
        texture?.replace(region: region, mipmapLevel: 0, withBytes: &pixelData, bytesPerRow: width*4)
        next_texture?.replace(region: region, mipmapLevel: 0, withBytes: &pixelData, bytesPerRow: width*4)
    }
    
    func random_init() {
        // Allocate a buffer
        var pixelData = [UInt8](repeating: 0, count: width * height * 4)

        // Fill with random colors
        for i in 0..<width*height {
            let value = UInt8.random(in: 0...1) * 255
            pixelData[i*4 + 0] = value // R
            pixelData[i*4 + 1] = value // G
            pixelData[i*4 + 2] = value // B
            pixelData[i*4 + 3] = 255   // A
        }
        let region = MTLRegionMake2D(0, 0, width, height)
        texture?.replace(region: region, mipmapLevel: 0, withBytes: &pixelData, bytesPerRow: width*4)
        next_texture?.replace(region: region, mipmapLevel: 0, withBytes: &pixelData, bytesPerRow: width*4)

    }
    
    func update(commandBuffer: MTLCommandBuffer, shared: Shared) {
        
        encode(commandBuffer: commandBuffer)

    }
    
    func encode(commandBuffer: MTLCommandBuffer) {
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return }

        encoder.setComputePipelineState(computePipeline)
        // REMEMBER: Index 0 is Write, Index 1 is Read (Swap these as mentioned in the previous fix)
        encoder.setTexture(next_texture, index: 0)
        encoder.setTexture(texture, index: 1)
        
        // 1. Use a 2D threadgroup shape (16x16)
        // This makes neighbor lookups much faster (Cache Locality)
        let threadsPerThreadgroup = MTLSize(width: 16, height: 16, depth: 1)
        
        // 2. Define total threads based on image size
        let threadsPerGrid = MTLSize(width: width, height: height, depth: 1)
        
        // 3. Use dispatchThreads (NOT dispatchThreadgroups)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerThreadgroup)

        encoder.endEncoding()
        
        // Swap
        (texture, next_texture) = (next_texture, texture)
    }
    
    
}
