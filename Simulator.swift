//
//  Simulation.swift
//  fluid_sim
//
//  Created by Peter Vine on 25/12/2025.
//
import MetalKit
import simd
import Combine
import Foundation
import SwiftUI

enum TextureMode: String, CaseIterable, Identifiable {
    case dye
    case vel
    case div
    case pres
    case bound
    
    var id: Self { self }
}

// Struct shared around various components
struct Shared {
    var FPS: Int?
    var shaderShared: ShaderShared
    var showLines: Bool
    var velRadius: Float
    var jacobiIters: Float
    var colour: SIMD3<Float> = [1, 1, 1]
    var lineGridRes: Float = -8
}

class Simulation: ObservableObject
{
    @Published var isPaused: Bool = false
    @Published var speed: Float = 0
    
    
    @Published var downscale: Float = 2
    
    private var shouldStep: Bool = false
    
    @Published var solver: Solver
    
    private var framesSinceLastUpdate: Int = 0
    
    @Published var shared: Shared
    
    
    private var solverProperty: SolverProperty?
    
    @Published var textureMode: TextureMode = .dye {
        didSet {
            setTexture(textureMode: textureMode)
        }
    }
    
    
    
    var targetWidth: Int = 0
    var targetHeight: Int = 0
    
    var width: Int = 0
    var height: Int = 0
    
    var device: MTLDevice?
    
    
    var computePipeline: MTLComputePipelineState?
    
    
    init(shared: Shared) {
        self.shared = shared
        solver = Solver()
    }
    
    
    func start(device: MTLDevice, library: MTLLibrary) {
        
        self.device = device
        
        solver.start(device: device, library: library)
        self.solverProperty = solver.dye

    }
    
    func step() {
        shouldStep = true
    }
    
    func setTargetSize(targetWidth: Int, targetHeight: Int) {
        self.targetWidth = targetWidth
        self.targetHeight = targetHeight
         
        if (height == 0) {
            restart()
        }
    }
    
    
    func restart() {
        rescale()
        
    }
    

    func handleTap(at location: CGPoint) {
        let zoom = shared.shaderShared.zoom
        let offset = shared.shaderShared.offset

        // 1. Get Normalized Coordinates (0.0 to 1.0)
        let normalizedX = Float(location.x) / Float(targetWidth)
        let normalizedY = Float(location.y) / Float(targetHeight)
        
        // 2. Apply the exact same logic as the Vertex Shader
        //    (Subtract 0.5, divide by zoom, add 0.5)
        let textureX = ((normalizedX - 0.5) / zoom) + 0.5 + offset.x
        let textureY = ((normalizedY - 0.5) / zoom) + 0.5 + offset.y
        
        // 3. Convert to Pixel Coordinates
        //    Downscale is handled automatically here IF simulation.width
        //    is the actual size of the low-res texture.
        let pixelX = Int(textureX * Float(width))
        let pixelY = Int(textureY * Float(height))
        
        //print("Click P:(\(pixelX), \(pixelY))")
        // Convert screen coordinates to Metal coordinates if needed
        // Update your simulation state here
    }
    
    func rescale() {
        resize(width: targetWidth / Int(downscale), height: targetHeight / Int(downscale))
    }

    
    func resize(width: Int, height: Int) {
        guard width > 0, height > 0 else { return }


        self.width = width
        self.height = height

        solver.resize(width: width, height: height)
        
    }
    
    

    func handleDrag(from: CGPoint, pixelDelta: CGPoint) {
          
        let zoom = shared.shaderShared.zoom
        let offset = shared.shaderShared.offset

        // 1. Get Normalized Coordinates (0.0 to 1.0)
        let normalizedX = Float(from.x) / Float(targetWidth)
        let normalizedY = Float(from.y) / Float(targetHeight)
        
        // 2. Apply the exact same logic as the Vertex Shader
        //    (Subtract 0.5, divide by zoom, add 0.5)
        let textureX = ((normalizedX - 0.5) / zoom) + 0.5 + offset.x
        let textureY = ((normalizedY - 0.5) / zoom) + 0.5 + offset.y
        
        // 3. Convert to Pixel Coordinates
        //    Downscale is handled automatically here IF simulation.width
        //    is the actual size of the low-res texture.
        let pixelX = textureX * Float(width)
        let pixelY = textureY * Float(height)
                
        
        
        let delta = SIMD2<Float> (Float(pixelDelta.x) / Float(targetWidth) * Float(width), Float(pixelDelta.y) / Float(targetHeight) * Float(height)) * 2
        
        solver.velocity.dragAt(from: SIMD2<Float>(pixelX, pixelY), delta: delta)
        
        solver.dye.dragAt(from: SIMD2<Float>(pixelX, pixelY))
    }
    
    func dragEnd() {
        solver.velocity.dragEnd()
        solver.dye.dragEnd()
    }
    
    func setTexture(textureMode: TextureMode) {
        switch(textureMode) {
        case .dye:
            self.solverProperty = solver.dye
        case .vel:
            self.solverProperty = solver.velocity
        case .div:
            self.solverProperty = solver.velDivergence
        case .pres:
            self.solverProperty = solver.pressure
        case .bound:
            self.solverProperty = solver.boundary
        }
    }
    
    func getTexture() -> MTLTexture? {
        return solverProperty?.getTexture()
    }
    
    func getIsSignedTexture() -> Bool {
        return solverProperty!.getIsSigned()
    }
    
    func update(commandBuffer: MTLCommandBuffer) {
        
        //dt taken care of by renderer
        
        // Pausing done with time difference, means pressure calculations still occur
        if (shouldStep) {
            shared.shaderShared.dt = 1/120
            shouldStep = false
        }
        else if (isPaused){
            shared.shaderShared.dt = 0.0

        }
        
        // Speed modifies dt, dt is only used in advection, which means it's not physically accurate, but is simple
        let power: Float = Float(pow(2.0, speed))
        shared.shaderShared.dt = shared.shaderShared.dt * power
        
        
        // Perform a solver step
        solver.encode(commandBuffer: commandBuffer, shared: shared)
    }
}
