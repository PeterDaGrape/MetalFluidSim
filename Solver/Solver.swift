//
//  Solver.swift
//  Conway
//
//  Created by Peter Vine on 02/01/2026.
//

import Metal
import SwiftUI


class Solver {
    
    
    var velocity: Velocity
    var advect: Advect
    
    var velDivergence: VelDivergence
    var divergence: Divergence
    
    var pressure: Pressure
    var jacobi: Jacobi
    
    var applyVelocity: ApplyVelocity
    
    var computePipeline: MTLComputePipelineState?
    
    var boundary: Boundary
    var boundarySolver: BoundarySolver
    var dye: Dye
    
    
    
    init() {
        
        velocity = Velocity()
        advect = Advect()
        
        velDivergence = VelDivergence()
        divergence = Divergence()
        
        pressure = Pressure()
        jacobi = Jacobi(boundarySolver: BoundarySolver())
        
        applyVelocity = ApplyVelocity()
        
        dye = Dye()
        
        boundary = Boundary()
        boundarySolver = BoundarySolver()
    }
    
    func start(device: MTLDevice, library: MTLLibrary) {
        velocity.start(device: device, library: library)
        advect.setup(device: device, library: library)
        
        velDivergence.start(device: device, library: library)
        divergence.setup(device: device, library: library)
        
        pressure.start(device: device, library: library)
        jacobi.setup(device: device, library: library)
        applyVelocity.setup(device: device, library: library)
        
        dye.start(device: device, library: library)
        
        
        boundary.start(device: device, library: library)
        boundarySolver.setup(device: device, library: library)
    }
    
    func resize(width: Int, height: Int) {
        velocity.resize(width: width, height: height)
        velDivergence.resize(width: width, height: height)
        pressure.resize(width: width, height: height)
        dye.resize(width: width, height: height)
        boundary.resize(width: width, height: height)
    }

    
    
    func encode(commandBuffer: MTLCommandBuffer, shared: Shared) {
        
        velocity.update(commandBuffer: commandBuffer, shared: shared)
        dye.update(commandBuffer: commandBuffer, shared: shared)
        
        // Self advection
        advect.compute(commandBuffer: commandBuffer, readTexture: velocity.read!, writeTexture: velocity.write!, velocity: velocity.read!, shared: shared)
        
        // Dye advection
        advect.compute(commandBuffer: commandBuffer, readTexture: dye.read!, writeTexture: dye.write!, velocity: velocity.read!, shared: shared)
        
        dye.swap()
        velocity.swap()

        boundarySolver.compute(commandBuffer: commandBuffer,
                                   boundary: boundary,
                               appliedTo: velocity.read!, // Apply to the texture we are about to read
                                   scale: -1.0)
        
        divergence.compute(commandBuffer: commandBuffer, readTexture: velocity.read!, writeTexture: velDivergence.write!, shared: shared)
        



        jacobi.compute(commandBuffer: commandBuffer, pressure: pressure, velDivergence: velDivergence, boundary: boundary, shared: shared)
        
        applyVelocity.compute(commandBuffer: commandBuffer, velocity: velocity, pressure: pressure, shared: shared)
        
        

        
        velDivergence.swap()
        boundarySolver.compute(commandBuffer: commandBuffer,
                                   boundary: boundary,
                               appliedTo: velocity.write!,
                                   scale: -1.0)
        velocity.swap()

    }
}
