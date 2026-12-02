//
//  ModelPrimitive.swift
//  VidEngine
//
//  Created by David Gavilan on 9/1/16.
//  Copyright © 2016 David Gavilan. All rights reserved.
//

import Metal
import MetalKit

/// A 3D model from a file.
public class ModelPrimitive : Primitive {
    
    private var _initVertices: [TexturedVertex] = []
    private var _initMeshes: [(indices: [UInt16], albedoId: String?, albedoUrl: URL?)] = []
    
    /// Asynchronously load a 3D model from a Json file.
    /// - parameters:
    ///   - forResource: resource name in the given Bundle.
    ///   - withExtension: extension of the resource. Although the extension can be anything, a Json file is expected.
    ///   - bundle: bundle where to look for the resource.
    ///   - completion: callback for when the resource is ready.
    @available(macOS 13.0, iOS 15.0, *)
    public static func loadAsync(forResource res: String, withExtension ext: String, bundle: Bundle) async throws -> ModelPrimitive? {
        guard let url = bundle.url(forResource: res, withExtension: ext) else {
            throw FileError.missing(res)
        }
        guard let json = try await DataIO.loadJson(url: url) else {
            throw FileError.empty(res)
        }
        return ModelPrimitive(json: json, bundle: bundle)
    }
    
    /// Create multiple instances of a model with a hash map from a Json file.
    public init?(json: [String: Any], bundle: Bundle?, instanceCount: Int) {
        super.init(instanceCount: instanceCount)
        do {
            try parseJson(json, bundle: bundle)
        } catch let error {
            NSLog(error.localizedDescription)
            return nil
        }
    }
    
    
    /// Create model with a hash map from a Json file.
    public convenience init?(json: [String: Any], bundle: Bundle?) {
        self.init(json: json, bundle: bundle, instanceCount: 1)
    }
    
    func parseJson(_ json: [String: Any], bundle: Bundle?) throws {
        guard let vertexData = json["vertices"] as? [NSNumber] else {
            throw SerializationError.missing("vertices")
        }
        guard let meshes = json["meshes"] as? [Any] else {
            throw SerializationError.missing("meshes")
        }
        if let name = json["name"] as? String {
            self.name = name
        }
        let materials = json["materials"] as? [String: Any]
        let numVertices = vertexData.count / 8
        let vertices = vertexData.map { $0.floatValue }
        _initVertices = [TexturedVertex].init(repeating: TexturedVertex(position: .zero, normal: .zero, uv: .zero), count: numVertices)
        for i in 0..<numVertices {
            let x = Vec3(vertices[8*i], vertices[8*i+1], vertices[8*i+2])
            let n = Vec3(vertices[8*i+3], vertices[8*i+1+4], vertices[8*i+2+5])
            let uv = Vec2(vertices[8*i+6], 1-vertices[8*i+7])
            _initVertices[i] = TexturedVertex(position: x, normal: n, uv: uv)
        }
        for m in meshes {
            guard let meshData = m as? [String: Any] else {
                continue
            }
            guard let indices = meshData["indices"] as? [UInt16] else {
                continue
            }
            var albedoId: String?
            var albedoURL: URL?
            if let materials = materials,
                let matName = meshData["material"] as? String,
                let mat = materials[matName] as? [String: Any],
                let albedoMap = mat["albedoMap"] as? String {
                albedoId = albedoMap
                if let bundle {
                    albedoURL = getUrl(forResource: albedoMap, bundle: bundle)
                } else {
                    // @todo load remote image if bundle is not provided and we have a remote URL
                }
            }
            _initMeshes.append((indices, albedoId, albedoURL))
        }
    } // parseJson
    
    init(vertices: [TexturedVertex], triangles: [UInt16]) {
        super.init(instanceCount: 1)
        _initVertices = vertices
        _initMeshes = [(triangles, nil, nil)]
    }
        
    override func initBuffers(_ renderer: Renderer) {
        super.initBuffers(renderer)
        if vertexBuffer == nil && _initVertices.count > 0 {
            let numVertices = _initVertices.count
            let vBuffer = renderer.createTexturedVertexBuffer(name + " VB", numElements: numVertices)
            let vb = vBuffer.contents().assumingMemoryBound(to: TexturedVertex.self)
            for i in 0..<_initVertices.count {
                vb[i] = _initVertices[i]
            }
            vertexBuffer = vBuffer
            _initVertices = []
        }
        if submeshes.isEmpty && _initMeshes.count > 0 {
            for m in _initMeshes {
                var submesh = Mesh()
                submesh.indexBuffer = renderer.createIndexBuffer(name + " IB", elements: m.indices)
                submesh.numIndices = m.indices.count
                let submeshIndex = submeshes.count
                submeshes.append(submesh)
                if let id = m.albedoId, let fileUrl = m.albedoUrl {
                    Task { @MainActor [weak self] in
                        do {
                            let texture = try await renderer.textureLibrary.getTexture(device: renderer.device, id: id, fileUrl: fileUrl, options: nil, addToCache: true)
                            self?.submeshes[submeshIndex].albedoTexture = texture
                        } catch {
                            NSLog("Failed to load texture \(id): \(error.localizedDescription)")
                        }
                    }
                }
            }
            _initMeshes = []
        }
    }

}
