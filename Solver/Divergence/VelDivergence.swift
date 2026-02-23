//
//  Divergence.swift
//  FluidSim
//
//  Created by Peter Vine on 05/01/2026.
//

import Metal


class VelDivergence: SolverProperty {


    
    
    
    var textureA: MTLTexture?
    var textureB: MTLTexture?

    var read: MTLTexture?
    var write: MTLTexture?
    
    
    var device: MTLDevice?
    
    init() {
        
    }
    
    func start(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
    }
    
    func resize(width: Int, height: Int) {
        guard width > 0, height > 0 else { return }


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
    
    func swap() {
        (read, write) = (write, read)
    }
    
    func getTexture() -> any MTLTexture {
        return read!
    }
    
    func getIsSigned() -> Bool {
        return true
    }
    
}
