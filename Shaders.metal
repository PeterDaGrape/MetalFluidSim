//
//  Shaders.metal
//  MetalStart
//
//  Created by Peter Vine on 05/06/2024.
//

#include <metal_stdlib>
using namespace metal;

#include "definitions.h"
#define M_PI 3.1415926535


struct Fragment {
    
    float4 position [[position]];
    float2 textureCoord [[attribute(1)]];
};


vertex Fragment vertexShader(const device   Vertex*         vertexArray[[buffer(0)]],
                             unsigned       int             vid [[vertex_id]],
                             constant       ShaderShared    &shared [[buffer(1)]])
{
    Vertex input = vertexArray[vid];
    Fragment output;

    // Apply viewport scaling and offsets to vertex positioning
    float2 uv = input.textureCoord;
    uv -= 0.5;                  // Shift origin to center
    uv *= (1.0 / shared.zoom);  // Apply zoom (e.g., 2.0 makes the texture look 2x bigger)
    uv += 0.5;                  // Shift back
    uv += shared.offset;        // Apply pan
    
    output.textureCoord = uv;
    output.position = float4(input.position.x, input.position.y, 0, 1);

    return output;
}


 fragment float4 fragmentShader(
                                Fragment in [[stage_in]],
                                texture2d<float> texture [[texture(0)]])
 {
     constexpr sampler colourSampler(filter::linear, address::clamp_to_edge);
     
     float4 colour = texture.sample(colourSampler, in.textureCoord);
     
     // Use for debugging signed textures
     //colour += 1;
     //colour /= 2;
     
     return colour;
 }
 
 fragment float4 signedFragmentShader (
    Fragment in [[stage_in]],
    texture2d<float> texture [[texture(0)]])
{
constexpr sampler colourSampler(filter::linear, address::clamp_to_edge);

float4 colour = texture.sample(colourSampler, in.textureCoord);

// Use for debugging signed textures
colour += 1;
colour /= 2;

return colour;
}


 
 kernel void advect(
    texture2d<float, access::sample> velocityRead    [[texture(0)]],
    texture2d<float, access::sample> targetRead      [[texture(1)]],
    texture2d<float, access::write>  targetWrite     [[texture(2)]],
    uint2                            gid             [[thread_position_in_grid]],
    constant         ShaderShared    &shared [[buffer(0)]])
 {
     float2 dims = float2(targetWrite.get_width(), targetWrite.get_height());
     // Offset sampling position to middle of cell
     float2 pos = float2(gid) + float2(0.5, 0.5);
     
     // Advecting uses "pull" system, and pulls velocity along the backwards velocity gradient
     float2 velocity = velocityRead.read(gid).xy;
     
     //correcting velocity directions
     float2 prevPos = pos - (shared.dt * velocity);
     
     // Use a sampler with linear interpolation to interpolate velocity
     constexpr sampler s(filter::linear, address::clamp_to_edge);
     
     // Position cell velocity would be last frame with current velocity
     float2 normPrevPos = prevPos / dims;
     // Sample at found position (linearly interpolated)
     float4 finalValue = targetRead.sample(s, normPrevPos);
     
     targetWrite.write(finalValue, gid);
 }




kernel void calculateDivergence(
    texture2d<float, access::read> velocityRead  [[texture(0)]],
    texture2d<float, access::write> targetWrite  [[texture(1)]],
    uint2                           gid          [[thread_position_in_grid]])
{
    uint w = targetWrite.get_width();
    uint h = targetWrite.get_height();

    // Ensure no out of bounds reads
    if (gid.x == 0 || gid.x >= w - 1 || gid.y == 0 || gid.y >= h - 1) {
        targetWrite.write(float4(0), gid);
        return;
    }

    // Cast to int to perform safe math
    int2 id = int2(gid);
    
    // Get the divergence using neighbours
    // No interpolation, just reading value at pixels
    float right = velocityRead.read(uint2(id + int2(1, 0))).x;
    float left  = velocityRead.read(uint2(id - int2(1, 0))).x;
    float up    = velocityRead.read(uint2(id + int2(0, 1))).y;
    float down  = velocityRead.read(uint2(id - int2(0, 1))).y;
    
    // Cell distance is 2, maybe worth having this scaled by a resolution for consistent physics on different resolutions
    float divergence = (right - left + up - down) * 0.5;
    
    targetWrite.write(float4(divergence), gid);
}



kernel void computeJacobi(
    texture2d<float, access::read>  pressureRead   [[texture(0)]],
    texture2d<float, access::read>  divergenceRead [[texture(1)]],
    texture2d<float, access::write> pressureWrite  [[texture(2)]],
    uint2                           gid            [[thread_position_in_grid]])
{
    uint w = pressureWrite.get_width();
    uint h = pressureWrite.get_height();

    // Ensure no out of bounds reads
    if (gid.x == 0 || gid.x >= w - 1 || gid.y == 0 || gid.y >= h - 1) {
        return;
    }

    
    int2 id = int2(gid);
    
    // Constants, for 3D, beta should be 6
    float alpha = -1.0;
    float beta  = 4.0;
    
    float pL = pressureRead.read(uint2(id - int2(1, 0))).x;
    float pR = pressureRead.read(uint2(id + int2(1, 0))).x;
    float pB = pressureRead.read(uint2(id - int2(0, 1))).x;
    float pT = pressureRead.read(uint2(id + int2(0, 1))).x;
    
    // Get divergence
    float b = divergenceRead.read(gid).r;
    
    float newPressure = (pL + pR + pB + pT + alpha * b) / beta;
    
    pressureWrite.write(float4(newPressure * 0.99, 0, 0, 1), gid);
}

kernel void updateVelocityWithPressure(
    texture2d<float, access::read>  velocityRead  [[texture(0)]],
    texture2d<float, access::read>  pressureRead  [[texture(1)]],
    texture2d<float, access::write> velocityWrite [[texture(2)]],
    uint2                           gid           [[thread_position_in_grid]])
{
    uint w = velocityWrite.get_width();
    uint h = velocityWrite.get_height();

    // Ensure no out of bounds reads
    if (gid.x == 0 || gid.x >= w - 1 || gid.y == 0 || gid.y >= h - 1) {
        return;
    }
    
    int2 id = int2(gid);
    
    // Get velocity at current cell
    float2 center = velocityRead.read(gid).xy;
    
    // Get neighbouring pressures
    float left  = pressureRead.read(uint2(id - int2(1, 0))).x;
    float right = pressureRead.read(uint2(id + int2(1, 0))).x;
    float down  = pressureRead.read(uint2(id - int2(0, 1))).x;
    float up    = pressureRead.read(uint2(id + int2(0, 1))).x;
    
    // Calculate pressure gradient
    float2 gradient = float2(right - left, up - down) * 0.5;
    
    velocityWrite.write(float4(center - gradient, 0, 1), gid);
}



kernel void updateVelocityKernel(
                                   texture2d<float, access::read_write> velocityTexture [[texture(0)]],
                                   constant float2&                     mousePos        [[buffer(0)]],
                                   constant float2&                     velocityDelta   [[buffer(1)]],
                                   constant float&                      radius          [[buffer(2)]],
                                   constant uint2&                      offset          [[buffer(3)]], // Added offset
                                   uint2                                gid             [[thread_position_in_grid]])
{
    // Applies a velocity to a position if the pixels are in the radius of the clicked position
    float2 pixelPos = float2(gid) + float2(offset);
    
    // Calculate distance from this pixel to the mouse
    float dist = distance(pixelPos, mousePos);
    
    if (dist < radius) {
        // Calculate influence based on distance (stronger at center)
        float influence = 1.0 - (dist / radius);
        
        // Read current velocity
        float4 currentVelocity = velocityTexture.read(gid);
        
        // Add the new velocity scaled by influence
        float2 newVel = currentVelocity.rg * 0.1 + (velocityDelta * influence * 0.8);
        
        velocityTexture.write(float4(newVel, 0.0, 1.0), uint2(pixelPos));
    }
}


kernel void updateDyeKernel(
    texture2d<float, access::read_write> dyeTexture [[texture(0)]],
    constant float2& mousePos [[buffer(0)]],
    constant float& radius [[buffer(2)]],
    constant uint2& offset [[buffer(3)]],
    constant float3& colour [[buffer(4)]],
    uint2 gid [[thread_position_in_grid]])
{
    // Applies dye to a location in the dye texture
    uint2 pixelPos = gid + offset;
    
    // Get distance from clicked point
    float dist = distance(float2(pixelPos), mousePos);
    
    if (dist < radius) {
        float influence = 1.0 - (dist / radius);
        
        // Get current dye
        float4 currentVal = dyeTexture.read(pixelPos);
        
        // Apply new dye scaled by some factor
        float3 newVal = currentVal.rgb + (colour * influence * 0.9);
        
        dyeTexture.write(float4(newVal, 1.0), pixelPos);
    }
}


kernel void enforceBoundary(
    texture2d<float, access::read>       boundaryMask  [[texture(0)]],
    texture2d<float, access::read_write> targetField   [[texture(1)]],
    constant float &scale [[buffer(0)]],
    uint2 gid [[thread_position_in_grid]])
{
    float4 mask = boundaryMask.read(gid);
    
    // If there is a value in the boundary texture
    if (mask.a > 0.5) {
        // Round the float normals to nearest integer direction
        int2 offset = int2(round(mask.rg));
        
        // Clamp neighbor position to texture bounds
        uint2 neighbor = uint2(clamp(int2(gid) + offset,
                                     int2(0),
                                     int2(targetField.get_width()-1,
                                          targetField.get_height()-1)));
        
        float4 val = targetField.read(neighbor);
        targetField.write(val * scale, gid);
    }
}
