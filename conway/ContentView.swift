//
//  ContentView.swift
//  fluid_sim
//
//  Created by Peter Vine on 23/12/2025.
//

import SwiftUI

import MetalKit



struct Shared {
    var paused: Bool
    var framesPerUpdate: Float = 1
    var restart: Bool
    var FPS: Int?
    var step: Bool = false
    var simShared: SimulationShared
    var shaderShared: ShaderShared
}



struct SimulationShared {
    var downscale: Float
    var dt: Float
};

func getScale () -> CGFloat {
    let screenObject = NSScreen.main
    
    guard let scale = screenObject?.backingScaleFactor else {
        return 1
    }
    return scale
}



struct ContentView: View {
    
    @State var w:Int32 = 0
    @State var h:Int32 = 0
    
    
    let scaleFactor: CGFloat = getScale()
    
    @State var dragBaseOffset: SIMD2<Float> = [0, 0]
    @State var zoomOffset: Float = 0
    
    @State var startSimulation = false
    
    @State var shared: Shared = Shared(paused: false, restart: false,
                                       simShared: SimulationShared(downscale: 5, dt:0),
                                       shaderShared: ShaderShared(zoom: 1, offset: [0, 0]))
    
    
    
    
    var body: some View {

        HStack {
            
            VStack {
                Text("FPS: " + String(Int(shared.FPS ?? 0)))
                
                Spacer()

                Text("Slow Down " + String(shared.framesPerUpdate))
                Slider(value: $shared.framesPerUpdate, in: 0...16, step: 1)
                
                HStack {
                    if (shared.paused) {
                        Button("Play", action: {
                            shared.paused = false
                        })
                        Button("Step", action: {
                            shared.step = true
                        })
                    } else {
                        Button("Pause", action: {
                            shared.paused = true
                        })

                    }
                }
                
                Spacer()
                Text("Downscale (needs restart) " + String(shared.simShared.downscale))
                Slider(value: $shared.simShared.downscale, in: 1...10, step: 1)

                Button("Restart", action: {
                    shared.restart.toggle()
                })
                
            }
            
            .frame(maxWidth: 200)
            
            if startSimulation {
                
                GeometryReader { geo in
                    MetalView(shared: $shared)
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in
                                    // Calculate normalized offset (0.0 to 1.0)
                                    let deltaX = Float(value.translation.width / geo.size.width) / shared.shaderShared.zoom
                                    let deltaY = Float(value.translation.height / geo.size.height) / shared.shaderShared.zoom
                                    
                                    // We subtract because dragging "down" moves the "camera" up
                                    shared.shaderShared.offset.x = dragBaseOffset.x - deltaX
                                    shared.shaderShared.offset.y = dragBaseOffset.y - deltaY
                                }
                                .onEnded { _ in
                                    // Save the position so the next drag starts from here
                                    dragBaseOffset = shared.shaderShared.offset
                                }
                        )
                        .gesture(
                            MagnificationGesture()
                                .onChanged { value in
                                    // Adjust sensitivity as needed
                                    shared.shaderShared.zoom = zoomOffset * Float(value)
                                    shared.shaderShared.zoom = max(1.0, shared.shaderShared.zoom)
                                        
                                }
                                .onEnded { _ in
                                    zoomOffset = shared.shaderShared.zoom
                                }
                        )
                }
                
            } else {
                
                
                Button(action: {startSimulation = true}) {
                    Text("Start Simulation")
                        .disabled(!startSimulation)
                }
            }
            
            
        }
    }
}

struct MetalView: NSViewRepresentable {
    
    @Binding var shared: Shared

    
    func makeCoordinator() -> Renderer {
        Renderer(self, shared: shared)
    }
    
    func makeNSView(context: Context) -> MTKView {
        let mtkView = MTKView()
        mtkView.delegate = context.coordinator
        mtkView.preferredFramesPerSecond = 120

        mtkView.enableSetNeedsDisplay = false
        
        if let metalDevice = MTLCreateSystemDefaultDevice() {
            mtkView.device = metalDevice
        }
        
        mtkView.framebufferOnly = false
        mtkView.drawableSize = mtkView.frame.size


      
        return mtkView
    }
    
    func updateNSView(_ nsView: MTKView, context: Context) {
        context.coordinator.shared = shared
    }
}


