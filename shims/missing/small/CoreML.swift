// MLModel's asynchronous predictions (iOS 17), on a thread of their own.
import CoreML

extension MLModel {
    public func prediction(from input: any MLFeatureProvider, options: MLPredictionOptions = MLPredictionOptions()) async throws -> any MLFeatureProvider {
        let box = UncheckedModel(model: self, input: input, options: options)
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async { continuation.resume(with: Result { try box.run() }) }
        }
    }
}
private struct UncheckedModel: @unchecked Sendable {
    let model: MLModel, input: any MLFeatureProvider, options: MLPredictionOptions
    func run() throws -> any MLFeatureProvider { try model.prediction(from: input, options: options) }
}
