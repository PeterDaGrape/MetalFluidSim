//
//  Die.swift
//  FluidSim
//
//  Created by Peter Vine on 06/01/2026.
//

import Metal
class Dye: SolverProperty {
    
    var textureA: MTLTexture?
    var textureB: MTLTexture?

    var read: MTLTexture?
    var write: MTLTexture?
    
    var width: Int = 0
    var height: Int = 0
    
    var device: MTLDevice?
    
    var drawPosition: SIMD2<Float> = [-1, -1]
    
    var computePipeline: MTLComputePipelineState!

    init() {

    }
    
    
    func start(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
        guard let computeFunction = library.makeFunction(name: "updateDyeKernel") else {
            fatalError("Unable to find updateDyeKernel function in the Metal library")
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

        let textureDescriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .rgba32Float,
                                                                         width: width,
                                                                         height: height,
                                                                         mipmapped: false)
        
        textureDescriptor.usage = [.shaderRead, .shaderWrite]

        // Start texture
        textureA = device?.makeTexture(descriptor: textureDescriptor)!
        
        // Replacing texture
        textureB = device?.makeTexture(descriptor: textureDescriptor)!
        
        read = textureA
        write = textureB
        
        
    }
    
    func update(commandBuffer: MTLCommandBuffer, shared: Shared) {
        let width = write!.width
        let height = write!.height
        
        
        if (drawPosition == SIMD2<Float> (-1, -1)) {
            return
        }
        
        
        let r = shared.velRadius
        let minX = max(0, Int(drawPosition.x - r))
        let minY = max(0, Int(drawPosition.y - r))
        let maxX = min(width - 1, Int(drawPosition.x + r))
        let maxY = min(height - 1, Int(drawPosition.y + r))
        
        
        let regionWidth = maxX - minX + 1
        let regionHeight = maxY - minY + 1
        
        
        guard let encoder = commandBuffer.makeComputeCommandEncoder() else { return
        }
        
        // If the radius is too small or off-screen, exit early
        if regionWidth <= 0 || regionHeight <= 0 {
            encoder.endEncoding()
            return
        }
        

        encoder.setComputePipelineState(computePipeline!)
        
        encoder.setTexture(read, index: 0)
        
        encoder.setBytes(&drawPosition, length: MemoryLayout<SIMD2<Float>>.stride, index: 0)

        
        var radius: Float = shared.velRadius
        encoder.setBytes(&radius, length: MemoryLayout<Float>.stride, index: 2)

        var offset = SIMD2<UInt32>(UInt32(minX), UInt32(minY))
        encoder.setBytes(&offset, length: MemoryLayout<SIMD2<UInt32>>.stride, index: 3)
        
        var colour = shared.colour
        encoder.setBytes(&colour, length: MemoryLayout<SIMD4<Float>>.stride, index: 4)

        
     
        let threadsPerThreadgroup = MTLSize(width: 16, height: 16, depth: 1)
        let threadsPerGrid = MTLSize(width: regionWidth, height: regionHeight, depth: 1)
        

        // 3. Use dispatchThreads (NOT dispatchThreadgroups)
        encoder.dispatchThreads(threadsPerGrid, threadsPerThreadgroup: threadsPerThreadgroup)
        

        encoder.endEncoding()
        
    }
    
    func dragAt(from: SIMD2<Float>) {
        // From is in normalised coordinates
        drawPosition = from
    }
    
    func dragEnd() {
        drawPosition = SIMD2<Float>(-1, -1)
    }

    func getTexture() -> any MTLTexture {
        return read!
    }
    
    // Helper to swap read/write pointers
    func swap() {
        (read, write) = (write, read)
    }
    
    func getIsSigned() -> Bool {
        return false
    }
    
}
