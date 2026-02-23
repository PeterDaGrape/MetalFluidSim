//
//  SolverProperty.swift
//  FluidSim
//
//  Created by Peter Vine on 02/01/2026.
//

import Metal



protocol SolverProperty {
    
    
    func resize(width: Int, height: Int)
    
    func swap()
    
    func getTexture() -> MTLTexture
    
    func getIsSigned() -> Bool
    
}
