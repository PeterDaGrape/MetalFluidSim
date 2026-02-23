//
//  ArrowShaders.metal
//  FluidSim
//
//  Created by Peter Vine on 11/01/2026.
//

#include <metal_stdlib>
using namespace metal;

#include "definitions.h"


struct VertexOut {
    float4 position [[position]];
    float4 color;
};

// Arrow vertices, standard orientation is up
constant float2 arrowVertices[] = {
    float2( 0.0,  1), // Tip
    float2(-0.1,  0), // Bottom Left
    float2( 0.1,  0)  // Bottom Right
};


vertex VertexOut arrowVertexShader(
    uint                    vertexID [[vertex_id]],
    uint                    instanceID [[instance_id]],
    texture2d<float>        dataTexture [[texture(0)]],
    constant ShaderShared   &shared [[buffer(1)]],
    constant uint2&         gridSize [[buffer(2)]]
) {
    VertexOut out;

    // Calculate grid arrow resides in
    uint gridX = instanceID % gridSize.x;
    uint gridY = instanceID / gridSize.x;

    // Sample the texture at the center of the grid cell
    float2 uv = (float2(gridX, gridY) + 0.5) / float2(gridSize);
        
    // Sample texture
    constexpr sampler s(coord::normalized, filter::linear);
    float4 data = dataTexture.sample(s, uv, level(0));

    // Get velocity (or direction) vector of arrow
    float2 direction = data.xy;
    
    // Apply offsets and scaling
    uv -= 0.5;               // Shift origin to center
    uv *= (shared.zoom);    // Apply zoom (e.g., 2.0 makes the texture look 2x bigger)
    uv += 0.5;               // Shift back
    uv += shared.offset;     // Apply pan
    
    
    
    // Hide arrows with no magnitude
    if (length(direction) < 0.01) {
        out.position = float4(0, 0, 0, 0); // Collapses primitive
        return out;
    }

    // Create rotation matrix for vertices
    // Normalize direction to get a unit vector for rotation
    float2 dir = normalize(direction);
    
    // Standard 2D rotation matrix constructed from direction vector
    float2x2 rotation = float2x2(float2(dir.y, -dir.x), float2(dir.x, -dir.y));

    
    float2 rawPos = arrowVertices[vertexID];
    
    // Scale the arrow
    float scale = 0.05;
    // Apply rotation matrix
    float2 rotatedPos = (rotation * rawPos) * scale;
    
    uv -= 0.5;                  // Shift origin to center
    uv *= (1.0 / shared.zoom);  // Apply zoom (e.g., 2.0 makes the texture look 2x bigger)
    uv += 0.5;                  // Shift back
    uv += shared.offset;        // Apply pan
    
    // Get normalised device coordinates
    float2 gridPosNDC = (uv * 2.0) - 1.0;
    
    gridPosNDC *= shared.zoom;
    gridPosNDC += shared.offset;
    
    
    gridPosNDC.y = -gridPosNDC.y;

    out.position = float4(gridPosNDC + rotatedPos, 0.0, 1.0);
    out.color = float4(1.0, 1.0, 1.0, 1.0); // White arrow

    return out;
}

fragment float4 arrowFragmentShader(VertexOut in [[stage_in]]) {
    return in.color;
}

