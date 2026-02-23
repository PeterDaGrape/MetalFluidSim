//
//  ContentView.swift
//  fluid_sim
//
//  Created by Peter Vine on 23/12/2025.
//

import SwiftUI

import MetalKit

// Used to translate UI points to pixels
func getScale () -> CGFloat {
    let screenObject = NSScreen.main
    
    guard let scale = screenObject?.backingScaleFactor else {
        return 1
    }
    return scale
}

// Conversion from SwiftUI to RGB components
extension Color {
    func toSimdColor() -> SIMD3<Float> {
        let nsColor = NSColor(self)
        let rgb = nsColor.usingColorSpace(.deviceRGB) ?? .black

        return SIMD3<Float>(
            Float(rgb.redComponent),
            Float(rgb.greenComponent),
            Float(rgb.blueComponent)
        )
    }
}

struct ContentView: View {
    
    @State var dragBaseOffset: SIMD2<Float> = [0, 0]
    @State var zoomOffset: Float = 0
    
    @State var startSimulation = false
    
    @StateObject var simulation = Simulation(
        shared: Shared(shaderShared: ShaderShared(zoom: 1, offset: [0, 0], dt: 1/60), showLines: false, velRadius: 5, jacobiIters: 5))
    
    
    var colorBinding: Binding<Color> {
        Binding<Color>(
            get: {
                Color(
                    red:        Double(simulation.shared.colour[0]),
                    green:      Double(simulation.shared.colour[1]),
                    blue:       Double(simulation.shared.colour[2]),
                    opacity: 1
                )
            },
            set: { newColor in
                simulation.shared.colour = newColor.toSimdColor()
            }
        )
    }

    var body: some View {

        HStack {
            
            VStack {
                Text("FPS: " + String(Int(simulation.shared.FPS ?? 0)))
                

                Text("Speed " + String(simulation.speed))
                Slider(value: $simulation.speed, in: 0...16, step: 1)
                
                Text("Painter radius " + String(simulation.shared.velRadius))
                Slider(value: $simulation.shared.velRadius, in: 1...100, step: 1)
                
                
                ColorPicker("Paint colour", selection: colorBinding)

                
                Text("Jacobi iterations " + String(simulation.shared.jacobiIters))
                Slider(value: $simulation.shared.jacobiIters, in: 1...100, step: 1)
                
                
                Button(action: {
                    simulation.isPaused.toggle()
                }) {
                    if (simulation.isPaused) {
                        Text("Play")
                    } else {
                        Text("Pause")
                    }
                }
                
                if (simulation.isPaused) {
                    Button("Step", action: {
                        simulation.step()
                    })
                }
                

                Spacer()
                Text("Texture mode")
                Picker("", selection: $simulation.textureMode) {
                    ForEach(TextureMode.allCases) { mode in
                        Text(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                
                Text("Arrow resolution" + String(simulation.shared.lineGridRes))
                Slider(value: $simulation.shared.lineGridRes, in: -10...0, step: 1)
                Toggle(isOn: $simulation.shared.showLines) {
                    Text("Show lines")
                }
                .toggleStyle(.checkbox)
                
                
                Text("Downscale (needs restart) " + String(simulation.downscale))
                Slider(value: $simulation.downscale, in: 1...32, step: 1)

                Button("Restart", action: {
                    simulation.restart()
                })
                
            }
            .frame(maxWidth: 200)
            
            if startSimulation {
                
                MetalView(simulation: simulation)
                    .gesture(
                        DragGesture(minimumDistance: 0)
                            .onChanged { value in
                                let scale = getScale()
                                let location = value.location
                                // Calculate normalized offset (0.0 to 1.0)
                                simulation.handleDrag(from: CGPoint(x: location.x * scale, y: location.y * scale), pixelDelta: CGPoint(x: value.translation.width * scale, y: value.translation.height * scale))
                            }
                            .onEnded { _ in
                                // Save the position so the next drag starts from here
                                simulation.dragEnd()
                            }
                    )
                    .gesture(
                        MagnificationGesture()
                            .onChanged { value in
                                // Adjust sensitivity as needed
                                simulation.shared.shaderShared.zoom = zoomOffset * Float(value)
                                simulation.shared.shaderShared.zoom = max(1.0, simulation.shared.shaderShared.zoom)
                                    
                            }
                            .onEnded { _ in
                                zoomOffset = simulation.shared.shaderShared.zoom
                            }
                    )
                    .onClickGesture { location in

                        
                        simulation.handleTap(at: location)
                     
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
    
    @ObservedObject var simulation: Simulation

    
    func makeCoordinator() -> Renderer {
        Renderer(self, simulation: simulation)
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
        context.coordinator.simulation = simulation
    }
    

}


