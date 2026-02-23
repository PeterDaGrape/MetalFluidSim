//
//  Boundary.swift
//  FluidSim
//
//  Created by Peter Vine on 06/01/2026.
//

import Metal

public class Boundary: SolverProperty {

    var read: MTLTexture?
    
    var width: Int = 0
    var height: Int = 0
    
    var device: MTLDevice?
    

    
    init() {

    }
    
    func start(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device

        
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
        read = device?.makeTexture(descriptor: textureDescriptor)!
        
        initialiseBoundary()
        
    }
    
    func initialiseBoundary() {
    
        var pixelData = [Float](repeating: 0, count: width * height * 4)

        
        // Left edge
        for y in 0..<height {
            pixelData[y * width * 4 + 0] = 1
            pixelData[y * width * 4 + 1] = 0
            pixelData[y * width * 4 + 2] = 0
            pixelData[y * width * 4 + 3] = 1
        }
        
        
        // Right edge
        for y in 0..<height {
            let base = (y * width + (width - 1)) * 4
            pixelData[base + 0] = -1   // x normal
            pixelData[base + 1] = 0   // y normal
            pixelData[base + 2] = 0
            pixelData[base + 3] = 1
        }
        
        // Top edge
        for x in 0..<width {
            let base = (x) * 4
            pixelData[base + 0] = 0
            pixelData[base + 1] = 1
            pixelData[base + 2] = 0
            pixelData[base + 3] = 1
        }
        
        // Bottom edge
        for x in 0..<width {
            let base = (x + (width * (height - 1))) * 4
            pixelData[base + 0] = 0
            pixelData[base + 1] = -1
            pixelData[base + 2] = 0
            pixelData[base + 3] = 1
        }
        
        // Corners
        
        // Top left
        pixelData[0] = 1
        pixelData[1] = 1
        pixelData[2] = 0
        pixelData[3] = 1
        
        // Top right
        pixelData[(width - 1) * 4 + 0] = -1
        pixelData[(width - 1) * 4 + 1] = 1
        pixelData[(width - 1) * 4 + 2] = 0
        pixelData[(width - 1) * 4 + 3] = 1
        
        
        // Bottom right
        let base2 = (width * height - 1) * 4
        pixelData[base2 + 0] = -1
        pixelData[base2 + 1] = -1
        pixelData[base2 + 2] = 0
        pixelData[base2 + 3] = 1
        
        // Bottom right
        let base3 = (width * (height - 1)) * 4
        pixelData[base3 + 0] = 1
        pixelData[base3 + 1] = -1
        pixelData[base3 + 2] = 0
        pixelData[base3 + 3] = 1
        
     
        
        let region = MTLRegionMake2D(0, 0, width, height)
        read?.replace(region: region, mipmapLevel: 0, withBytes: &pixelData, bytesPerRow: width*16)

    
        
        
    }
    
    func getTexture() -> any MTLTexture {
        return read!
    }
    
    // Helper to swap read/write pointers
    func swap() {
        
    }
    
    func getIsSigned() -> Bool {
        true
    }
    
}
