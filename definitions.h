//
//  definitions.h
//  Slime
//
//  Created by Peter Vine on 13/06/2024.
//

#ifndef definitions_h
#define definitions_h


#endif /* definitions_h */

#include <simd/simd.h>



struct Vertex {
    vector_float2 position;
    vector_float2 textureCoord;
};

// Information passed to shaders
struct ShaderShared {
    
    float zoom;
    vector_float2 offset;
    float dt;
};


