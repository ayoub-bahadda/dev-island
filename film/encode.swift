// Films the release film: a 3D MacBook whose screen plays what `dev-island --film` draws.
//
//   dev-island --film | encode sound.wav out.mp4            the film
//   dev-island --film | encode sound.wav dir 1.5 7.2 …      just those seconds, as PNG
//
// Each frame on stdin is 14 floats (see `camera` in src/film.blood), the Mac's screen and the titles
// over the picture, both raw BGRA.
import AVFoundation
import AppKit
import CoreImage
import Metal
import SceneKit

let W = 1920, H = 1080, FPS = 60
let SW = 2400, SH = 1560
let args = CommandLine.arguments
guard args.count >= 3 else { fatalError("usage: encode sound.wav out.mp4 | encode sound.wav dir seconds…") }
let stills = args.dropFirst(3).compactMap { Double($0) }
let space = CGColorSpace(name: CGColorSpace.sRGB)!

let device = MTLCreateSystemDefaultDevice()!
let queue = device.makeCommandQueue()!
let ci = CIContext(mtlCommandQueue: queue, options: [.workingColorSpace: space, .cacheIntermediates: false])

// ---------- the Mac ----------

/// Centimetres. The hinge is the origin; the screen stands behind the keyboard.
let glassW: CGFloat = 30, glassH: CGFloat = 19.5, bezel: CGFloat = 0.45

func metal(_ white: CGFloat, rough: CGFloat, metalness: CGFloat = 1) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .physicallyBased
    m.diffuse.contents = NSColor(white: white, alpha: 1)
    m.metalness.contents = metalness
    m.roughness.contents = rough
    return m
}

/// A slab with round corners, lying in x/y and `depth` thick.
func slab(_ w: CGFloat, _ h: CGFloat, _ depth: CGFloat, radius: CGFloat, chamfer: CGFloat, _ m: SCNMaterial) -> SCNNode {
    let path = NSBezierPath(roundedRect: NSRect(x: -w / 2, y: -h / 2, width: w, height: h), xRadius: radius, yRadius: radius)
    path.flatness = 0.01
    let shape = SCNShape(path: path, extrusionDepth: depth)
    shape.chamferRadius = chamfer
    shape.materials = [m]
    return SCNNode(geometry: shape)
}

let scene = SCNScene()
scene.background.contents = NSColor.black

/// What the metal reflects: a dark studio with two softboxes.
func studio() -> CGImage {
    let c = CGContext(data: nil, width: 1024, height: 512, bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    c.setFillColor(CGColor(gray: 0.015, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 1024, height: 512))
    func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ g: CGFloat) {
        for i in 0..<24 {
            let k = CGFloat(i) / 24
            c.setFillColor(CGColor(gray: g, alpha: 0.14))
            c.fill(CGRect(x: x + w * k * 0.3, y: y + h * k * 0.3, width: w * (1 - 0.6 * k), height: h * (1 - 0.6 * k)))
        }
    }
    box(120, 330, 260, 130, 1); box(640, 350, 300, 110, 0.9); box(430, 440, 160, 60, 0.8)
    return c.makeImage()!
}
scene.lightingEnvironment.contents = studio()
scene.lightingEnvironment.intensity = 2.4

let silver = metal(0.62, rough: 0.30)
let black = metal(0.004, rough: 0.22, metalness: 0)
let keyInk = metal(0.012, rough: 0.55, metalness: 0)

let mac = SCNNode()
scene.rootNode.addChildNode(mac)
let base = slab(glassW + 2 * bezel, 22, 1.0, radius: 1.3, chamfer: 0.22, silver)
base.eulerAngles.x = -.pi / 2
base.position = SCNVector3(0, -0.55, 11.2)
mac.addChildNode(base)
let well = slab(27.4, 10.6, 0.06, radius: 0.5, chamfer: 0, keyInk)
well.eulerAngles.x = -.pi / 2
well.position = SCNVector3(0, -0.06, 7.2)
mac.addChildNode(well)
let cap = SCNBox(width: 1.62, height: 0.12, length: 1.52, chamferRadius: 0.06)
cap.materials = [metal(0.03, rough: 0.6, metalness: 0)]
for row in 0..<6 {
    for col in 0..<14 {
        if row == 5 && (4...8).contains(col) { continue }
        let k = SCNNode(geometry: cap)
        k.position = SCNVector3(-12.48 + 1.92 * CGFloat(col), 0.02, 2.85 + 1.74 * CGFloat(row))
        mac.addChildNode(k)
    }
}
let bar = SCNBox(width: 9.3, height: 0.12, length: 1.52, chamferRadius: 0.06)
bar.materials = cap.materials
let spaceBar = SCNNode(geometry: bar)
spaceBar.position = SCNVector3(-0.96, 0.02, 2.85 + 1.74 * 5)
mac.addChildNode(spaceBar)
let pad = slab(12.6, 7.6, 0.03, radius: 0.5, chamfer: 0, metal(0.46, rough: 0.55))
pad.eulerAngles.x = -.pi / 2
pad.position = SCNVector3(0, -0.04, 17.0)
mac.addChildNode(pad)

let lid = SCNNode()
mac.addChildNode(lid)
let lidH = glassH + 2 * bezel + 0.5
let shell = slab(glassW + 2 * bezel, lidH, 0.42, radius: 1.3, chamfer: 0.14, silver)
shell.position = SCNVector3(0, lidH / 2, -0.26)
lid.addChildNode(shell)
let face = slab(glassW + 2 * bezel - 0.16, lidH - 0.16, 0.02, radius: 1.22, chamfer: 0, black)
face.position = SCNVector3(0, lidH / 2, -0.045)
lid.addChildNode(face)
let panel = SCNPlane(width: glassW, height: glassH)
panel.cornerRadius = 0.85
let screenInk = SCNMaterial()
screenInk.lightingModel = .constant
screenInk.diffuse.mipFilter = .linear
screenInk.diffuse.maxAnisotropy = 16
screenInk.diffuse.intensity = 1.22
panel.materials = [screenInk]
let screen = SCNNode(geometry: panel)
screen.position = SCNVector3(0, 0.5 + bezel + glassH / 2, 0.0)
lid.addChildNode(screen)

let floor = SCNFloor()
floor.reflectivity = 0.22
floor.reflectionFalloffEnd = 26
floor.reflectionResolutionScaleFactor = 0.5
floor.materials = [metal(0.0, rough: 0.5, metalness: 0)]
let ground = SCNNode(geometry: floor)
ground.position.y = -1.08
scene.rootNode.addChildNode(ground)

func lamp(_ type: SCNLight.LightType, _ color: NSColor, _ at: SCNVector3) -> SCNNode {
    let n = SCNNode()
    n.light = SCNLight()
    n.light!.type = type
    n.light!.color = color
    n.position = at
    return n
}
/// Runs along the lid's top edge at the start.
let sweep = lamp(.omni, .white, SCNVector3(0, 24, 5))
lid.addChildNode(sweep)
/// The red that leaks from the notch.
let leak = lamp(.omni, NSColor(red: 1, green: 0.06, blue: 0.14, alpha: 1), SCNVector3(0, 19.6, 1.6))
lid.addChildNode(leak)
/// The screen lights the keyboard.
let spill = lamp(.omni, NSColor(red: 1, green: 0.62, blue: 0.62, alpha: 1), SCNVector3(0, 9, 7))
lid.addChildNode(spill)

/// What the closed Mac shows when an agent calls: a red line where the notch is.
let slit = SCNBox(width: 4.6, height: 0.16, length: 0.1, chamferRadius: 0.05)
let slitInk = SCNMaterial()
slitInk.lightingModel = .constant
slitInk.diffuse.contents = NSColor(red: 1, green: 0.10, blue: 0.20, alpha: 1)
slitInk.diffuse.intensity = 2.5
slit.materials = [slitInk]
let calling = SCNNode(geometry: slit)
calling.position = SCNVector3(0, 0.02, 22.28)
scene.rootNode.addChildNode(calling)
let glow = lamp(.omni, NSColor(red: 1, green: 0.06, blue: 0.14, alpha: 1), SCNVector3(0, 0.9, 24.4))
scene.rootNode.addChildNode(glow)

let eye = SCNNode()
let cam = SCNCamera()
cam.zNear = 0.3; cam.zFar = 600
cam.wantsHDR = true
cam.wantsExposureAdaptation = false
cam.bloomThreshold = 0.82
cam.bloomBlurRadius = 14
cam.vignettingPower = 0.9
cam.vignettingIntensity = 0.55
cam.wantsDepthOfField = true
cam.apertureBladeCount = 7
eye.camera = cam
scene.rootNode.addChildNode(eye)

let renderer = SCNRenderer(device: device, options: nil)
renderer.scene = scene
renderer.pointOfView = eye

// ---------- a frame ----------

func texture(_ w: Int, _ h: Int, _ format: MTLPixelFormat, _ usage: MTLTextureUsage, samples: Int = 1) -> MTLTexture {
    let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: format, width: w, height: h, mipmapped: samples == 1 && usage == [.shaderRead, .renderTarget])
    d.usage = usage
    d.storageMode = samples > 1 || format == .depth32Float ? .private : .shared
    if samples > 1 { d.textureType = .type2DMultisample; d.sampleCount = samples; d.mipmapLevelCount = 1 }
    return device.makeTexture(descriptor: d)!
}
let screenTex = texture(SW, SH, .bgra8Unorm_srgb, [.shaderRead, .renderTarget])
let titleTex = texture(W, H, .bgra8Unorm, [.shaderRead])
let shot = texture(W, H, .bgra8Unorm_srgb, [.renderTarget, .shaderRead, .pixelFormatView])
let many = texture(W, H, .bgra8Unorm_srgb, [.renderTarget], samples: 4)
let deep = texture(W, H, .depth32Float, [.renderTarget], samples: 4)
screenInk.diffuse.contents = screenTex

func pose(_ v: [Float]) {
    let f = v.map { CGFloat($0) }
    SCNTransaction.begin()
    SCNTransaction.disableActions = true
    lid.eulerAngles.x = -f[7] * .pi / 180
    // From desktop points to the glass.
    let target = SCNVector3((f[0] - 600) / 1200 * glassW, (390 - f[1]) / 780 * glassH, 0)
    let yaw = f[3] * .pi / 180, pitch = f[4] * .pi / 180
    // The camera is set against an open lid, so closing it doesn't drag the camera along.
    let keep = lid.eulerAngles.x
    lid.eulerAngles.x = -14 * .pi / 180
    let at = SCNVector3(target.x + f[2] * sin(yaw) * cos(pitch), target.y + f[2] * sin(pitch), f[2] * cos(yaw) * cos(pitch))
    let from = screen.convertPosition(at, to: nil), to = screen.convertPosition(target, to: nil)
    lid.eulerAngles.x = keep
    eye.position = from
    eye.look(at: to, up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    eye.localRotate(by: SCNQuaternion(0, 0, sin(f[5] * .pi / 360), cos(f[5] * .pi / 360)))
    if f[13] > 0 {
        // Low, in front of the closed Mac.
        let u = f[13]
        eye.position = SCNVector3(-7 + 7 * u, 5.0, 66 - 7 * u)
        eye.look(at: SCNVector3(0, 3.6, 22), up: SCNVector3(0, 1, 0), localFront: SCNVector3(0, 0, -1))
    }
    cam.fieldOfView = f[6]
    cam.projectionDirection = .vertical
    cam.focusDistance = f[13] > 0 ? 42 : f[2]
    // Close shots are shallow; the whole Mac is sharp.
    cam.fStop = f[2] < 20 ? 1.6 + f[2] * 0.12 : 16
    sweep.position.x = -22 + 44 * f[8]
    sweep.light!.intensity = 2600 * sin(.pi * min(max(f[8], 0), 1)) + 260
    screenInk.multiply.contents = NSColor(white: 0.03 + 0.97 * f[9], alpha: 1)
    let shut = f[7] < -80
    leak.light!.intensity = shut ? 0 : 5200 * f[11]
    glow.light!.intensity = shut ? 9000 * f[11] : 0
    calling.isHidden = !shut
    calling.opacity = min(f[11], 1)
    spill.light!.intensity = 90 * f[9] * max(0, cos(max(0, -f[7]) * .pi / 180))
    cam.bloomIntensity = 0.35 + 0.9 * min(f[11], 1.2)
    SCNTransaction.commit()
}

/// Black at the foot of the picture, clear a little above the captions.
let foot = CIFilter(name: "CISmoothLinearGradient", parameters: ["inputPoint0": CIVector(x: 0, y: 60), "inputPoint1": CIVector(x: 0, y: 520), "inputColor0": CIColor(red: 0, green: 0, blue: 0, alpha: 0.88), "inputColor1": CIColor(red: 0, green: 0, blue: 0, alpha: 0)])!.outputImage!

func render(_ time: Double, _ light: Float, _ shade: Float) -> CIImage {
    let buffer = queue.makeCommandBuffer()!
    let blit = buffer.makeBlitCommandEncoder()!
    blit.generateMipmaps(for: screenTex)
    blit.endEncoding()
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = many
    pass.colorAttachments[0].resolveTexture = shot
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .multisampleResolve
    pass.depthAttachment.texture = deep
    pass.depthAttachment.loadAction = .clear
    pass.depthAttachment.clearDepth = 1
    renderer.render(atTime: time, viewport: CGRect(x: 0, y: 0, width: W, height: H), commandBuffer: buffer, passDescriptor: pass)
    buffer.commit()
    buffer.waitUntilCompleted()
    let flat = shot.makeTextureView(pixelFormat: .bgra8Unorm)!
    let flip = CGAffineTransform(scaleX: 1, y: -1).translatedBy(x: 0, y: -CGFloat(H))
    var img = CIImage(mtlTexture: flat, options: [.colorSpace: space])!.transformed(by: flip)
    if light < 0.999 {
        let g = CGFloat(light)
        img = img.applyingFilter("CIColorMatrix", parameters: ["inputRVector": CIVector(x: g, y: 0, z: 0, w: 0), "inputGVector": CIVector(x: 0, y: g, z: 0, w: 0), "inputBVector": CIVector(x: 0, y: 0, z: g, w: 0)])
    }
    if shade > 0.001 {
        let dim = foot.applyingFilter("CIColorMatrix", parameters: ["inputAVector": CIVector(x: 0, y: 0, z: 0, w: CGFloat(shade))])
        img = dim.composited(over: img)
    }
    let over = CIImage(mtlTexture: titleTex, options: [.colorSpace: space])!.transformed(by: flip)
    // Titles are drawn on black: add them.
    return over.applyingFilter("CIScreenBlendMode", parameters: [kCIInputBackgroundImageKey: img]).cropped(to: CGRect(x: 0, y: 0, width: W, height: H))
}

// ---------- in and out ----------

func fill(_ p: UnsafeMutableRawPointer, _ n: Int) -> Bool {
    var got = 0
    while got < n {
        let k = read(0, p + got, n - got)
        if k <= 0 { return false }
        got += k
    }
    return true
}
let screenBytes = UnsafeMutableRawPointer.allocate(byteCount: SW * SH * 4, alignment: 16)
let titleBytes = UnsafeMutableRawPointer.allocate(byteCount: W * H * 4, alignment: 16)
var head = [Float](repeating: 0, count: 14)

func next() -> Bool {
    guard head.withUnsafeMutableBytes({ fill($0.baseAddress!, 56) }), fill(screenBytes, SW * SH * 4), fill(titleBytes, W * H * 4) else { return false }
    return true
}
func load() {
    screenTex.replace(region: MTLRegionMake2D(0, 0, SW, SH), mipmapLevel: 0, withBytes: screenBytes, bytesPerRow: SW * 4)
    titleTex.replace(region: MTLRegionMake2D(0, 0, W, H), mipmapLevel: 0, withBytes: titleBytes, bytesPerRow: W * 4)
}

if !stills.isEmpty {
    var n = 0, k = 0
    while k < stills.count, next() {
        let t = Double(n) / Double(FPS)
        // SceneKit needs a frame or two before its effects settle.
        if t >= stills[k] - 0.05 { load(); pose(head) ; let img = render(t, head[10], head[12])
            if t >= stills[k] {
                try! ci.writePNGRepresentation(of: img, to: URL(fileURLWithPath: "\(args[2])/\(String(format: "%06.2f", stills[k])).png"), format: .BGRA8, colorSpace: space)
                k += 1
            }
        }
        n += 1
    }
    exit(0)
}

let out = URL(fileURLWithPath: args[2])
try? FileManager.default.removeItem(at: out)
let writer = try! AVAssetWriter(outputURL: out, fileType: .mp4)
writer.shouldOptimizeForNetworkUse = true
let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
    AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: W, AVVideoHeightKey: H,
    AVVideoColorPropertiesKey: [AVVideoColorPrimariesKey: AVVideoColorPrimaries_ITU_R_709_2, AVVideoTransferFunctionKey: AVVideoTransferFunction_ITU_R_709_2, AVVideoYCbCrMatrixKey: AVVideoYCbCrMatrix_ITU_R_709_2],
    AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 5_200_000, AVVideoProfileLevelKey: AVVideoProfileLevelH264HighAutoLevel, AVVideoMaxKeyFrameIntervalKey: 60],
])
video.expectsMediaDataInRealTime = false
let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
    kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: W, kCVPixelBufferHeightKey as String: H, kCVPixelBufferMetalCompatibilityKey as String: true,
])
let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: [AVFormatIDKey: kAudioFormatMPEG4AAC, AVSampleRateKey: 44100, AVNumberOfChannelsKey: 2, AVEncoderBitRateKey: 256_000])
audio.expectsMediaDataInRealTime = false
writer.add(video)
writer.add(audio)
guard writer.startWriting() else { fatalError("\(writer.error!)") }
writer.startSession(atSourceTime: .zero)

let asset = AVURLAsset(url: URL(fileURLWithPath: args[1]))
let reader = try! AVAssetReader(asset: asset)
let track = AVAssetReaderTrackOutput(track: asset.tracks(withMediaType: .audio)[0], outputSettings: [AVFormatIDKey: kAudioFormatLinearPCM])
reader.add(track)
reader.startReading()
let done = DispatchSemaphore(value: 0)
audio.requestMediaDataWhenReady(on: DispatchQueue(label: "audio")) {
    while audio.isReadyForMoreMediaData {
        guard let s = track.copyNextSampleBuffer() else { audio.markAsFinished(); done.signal(); return }
        audio.append(s)
    }
}

var n = 0
while next() {
    autoreleasepool {
        load()
        pose(head)
        let img = render(Double(n) / Double(FPS), head[10], head[12])
        var buffer: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pixels.pixelBufferPool!, &buffer)
        ci.render(img, to: buffer!, bounds: CGRect(x: 0, y: 0, width: W, height: H), colorSpace: space)
        while !video.isReadyForMoreMediaData { usleep(500) }
        pixels.append(buffer!, withPresentationTime: CMTime(value: CMTimeValue(n), timescale: CMTimeScale(FPS)))
    }
    n += 1
}
video.markAsFinished()
done.wait()
let end = DispatchSemaphore(value: 0)
writer.finishWriting { end.signal() }
end.wait()
print("\(n) frames, \(writer.status == .completed ? "ok" : "\(writer.error!)")")
exit(writer.status == .completed ? 0 : 1)
