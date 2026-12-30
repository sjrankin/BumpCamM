import Foundation
import CoreGraphics
import Testing
@testable import BumpCamM

/// GPU smoke tests: every shape renders something.
@MainActor
struct RendererTests {
    /// The number of pixels in a snapshot that are not the black background.
    private func litPixels(_ image: CGImage) throws -> Int {
        let data = try #require(image.dataProvider?.data as Data?)
        return stride(from: 0, to: data.count, by: 4).count { index in
            data[index] > 8 || data[index + 1] > 8 || data[index + 2] > 8
        }
    }

    /// Each shape draws the demo pattern over a good part of the picture.
    @Test(arguments: ShapeKind.allCases)
    func rendersShape(shape: ShapeKind) async throws {
        let renderer = Renderer()
        renderer.settings.shape = shape
        renderer.camera.resize(to: [320, 200])
        let image = try #require(await renderer.snapshot(width: 320, height: 200))
        #expect(try litPixels(image) > 3_000)
    }

    /// The "None" shape keeps the source's colors, whatever the color and light settings.
    @Test func pictureIsUnaltered() async throws {
        let space = try #require(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try #require(CGContext(
            data: nil, width: 160, height: 100, bitsPerComponent: 8, bytesPerRow: 0,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.setFillColor(red: 200 / 255, green: 100 / 255, blue: 50 / 255, alpha: 1)
        context.fill(CGRect(x: 0, y: 0, width: 160, height: 100))
        let renderer = Renderer()
        let texture = try #require(context.makeImage().flatMap(renderer.makeTexture))
        renderer.show(still: texture)
        renderer.settings.shape = .picture
        renderer.settings.light = 0
        renderer.settings.levels = 2
        renderer.camera.resize(to: [320, 200])
        let image = try #require(await renderer.snapshot(width: 320, height: 200))
        let data = try #require(image.dataProvider?.data as Data?)
        // The snapshot is stored as blue, green, red. Check a corner and the middle.
        for offset in [0, (100 * 320 + 160) * 4] {
            #expect(abs(Int(data[offset]) - 50) <= 1)
            #expect(abs(Int(data[offset + 1]) - 100) <= 1)
            #expect(abs(Int(data[offset + 2]) - 200) <= 1)
        }
    }

    /// Varying the size by a channel shrinks the shapes of cells with low values.
    @Test(arguments: ChannelMode.sizeChoices.dropFirst())
    func sizeModeShrinksShapes(mode: ChannelMode) async throws {
        let renderer = Renderer()
        renderer.settings.shape = .squares
        renderer.settings.heightMode = .none
        renderer.camera.resize(to: [320, 200])
        let uniform = try #require(await renderer.snapshot(width: 320, height: 200))
        renderer.settings.sizeMode = mode
        let varied = try #require(await renderer.snapshot(width: 320, height: 200))
        #expect(try litPixels(varied) < litPixels(uniform))
    }

    /// Enlarging by a channel grows the shapes beyond their set size.
    @Test func enlargingGrowsShapes() async throws {
        let renderer = Renderer()
        renderer.settings.shape = .squares
        renderer.settings.heightMode = .none
        renderer.settings.shapeSize = 0.5
        renderer.camera.resize(to: [320, 200])
        let uniform = try #require(await renderer.snapshot(width: 320, height: 200))
        renderer.settings.sizeMode = .brightness
        renderer.settings.sizeDirection = .enlarge
        let enlarged = try #require(await renderer.snapshot(width: 320, height: 200))
        #expect(try litPixels(enlarged) > litPixels(uniform))
    }

    /// A size mode adds node dots to the wireframes: brighter pixels on the plain one, and dark
    /// marks on the filled one.
    @Test(arguments: [ShapeKind.wireframe, .filledWireframe])
    func sizeModeAddsDots(shape: ShapeKind) async throws {
        let renderer = Renderer()
        renderer.settings.shape = shape
        renderer.camera.resize(to: [320, 200])
        let plain = try #require(await renderer.snapshot(width: 320, height: 200))
        renderer.settings.sizeMode = .brightness
        let dotted = try #require(await renderer.snapshot(width: 320, height: 200))
        #expect(dotted.dataProvider?.data as Data? != plain.dataProvider?.data as Data?)
        if shape == .wireframe {
            #expect(try litPixels(dotted) > litPixels(plain))
        }
    }

    /// The height field matches the grid and the height setting.
    @Test func readsBackHeights() async throws {
        let renderer = Renderer()
        renderer.settings.heightAmount = 3
        let field = try #require(await renderer.makeHeightField())
        #expect(field.columns == 64)
        #expect(field.rows == 36)
        // The white disc in the middle of the demo pattern has full brightness.
        #expect(field.clearanceHeight(at: .zero) > 2.9)
    }
}
