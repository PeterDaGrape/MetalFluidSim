//
//  Shaders.metal
//  MetalStart
//
//  Created by Peter Vine on 05/06/2024.
//

#include <metal_stdlib>
using namespace metal;

#include "definitions.h"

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
    

    float2 uv = input.textureCoord;
    uv -= 0.5;               // Shift origin to center
    uv *= (1.0 / shared.zoom); // Apply zoom (e.g., 2.0 makes the texture look 2x bigger)
    uv += 0.5;               // Shift back
    uv += shared.offset;     // Apply pan
    
    output.textureCoord = uv;
    
    output.position = float4(input.position.x, input.position.y, 0, 1);

    return output;
}



fragment float4 fragmentShader(Fragment             in                  [[stage_in]],
                               texture2d<float>     texture             [[texture(0)]])
{
    constexpr sampler colourSampler(mip_filter::nearest,
                                    mag_filter::nearest,
                                    min_filter::nearest,
                                    address::repeat);

    float4 colour = texture.sample(colourSampler, in.textureCoord);
    return colour;
}



kernel void calculateCell(
                          texture2d<half, access::read>         currentFrame    [[texture(0)]],
                          texture2d<half, access::write>        nextFrame       [[texture(1)]],
                          uint2                                 position        [[thread_position_in_grid]]
                      ) {
    
    uint width = currentFrame.get_width();
    uint height = currentFrame.get_height();

    int2 offsets[8] = {
        int2(-1, -1), int2(0, -1), int2(1, -1),
        int2(-1,  0),            int2(1,  0),
        int2(-1,  1), int2(0,  1), int2(1,  1)
    };

    uint neighboursAlive = 0;

    for (int i = 0; i < 8; i++) {
        int2 neighborPos = int2(position) + offsets[i];

        // Wrap around edges (toroidal topology)
        neighborPos.x = (neighborPos.x + width) % width;
        neighborPos.y = (neighborPos.y + height) % height;

        half4 neighborPixel = currentFrame.read(uint2(neighborPos));
        if (neighborPixel.x > 0.0) { // or some threshold to consider "alive"
            neighboursAlive += 1;
        }
    }

    // Example: write something based on neighbours
    half4 currentPixel = currentFrame.read(position);
    
    half4 value = 0;
    
    // alive
    if (currentPixel.r != 0)
    {
        if (neighboursAlive < 2) value = 0;
        else if (neighboursAlive > 3) value = 0;
        else value = 1;
        
    } else {
        if (neighboursAlive == 3) value = 1;
        else value = 0;
    }
        

    nextFrame.write(half4(value), position);
    
}
