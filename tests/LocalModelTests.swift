import Foundation

@main struct LocalModelTests {
    static func main() throws {
        let ollama = try LocalModelDecoder.decode(.ollama, data: Data(#"{"models":[{"model":"org/a model:8b","size":8589934592,"size_vram":7516192768,"context_length":8192,"expires_at":"2026-11-23T10:00:00.123456Z"}]}"#.utf8))
        assert(ollama.count == 1 && ollama[0].memoryBytes == 8589934592)
        assert(ollama[0].gpuBytes == 7516192768 && ollama[0].contextLength == 8192)
        assert(ollama[0].expiresAt != nil && ollama[0].liveRate == nil)
        assert(!ollama[0].canAbortRequests && !ollama[0].isEstimated)
        let omlx = try LocalModelDecoder.decode(.omlx, data: Data(#"{"active_models":{"models":[{"id":"org/a model:8b","actual_size":0,"estimated_size":5368709120,"request_abort":true,"active_requests":1,"generating":[{"request_id":"r/1","generated_tokens":1024,"prompt_tokens":3840,"tokens_per_second":42.5}]}]}}"#.utf8))
        assert(omlx[0].id != ollama[0].id, "Provider IDs must not collide")
        assert(omlx[0].isEstimated && omlx[0].memoryBytes == 5368709120)
        assert(omlx[0].liveRate == 42.5 && omlx[0].canAbortRequests)
        assert(omlx[0].requests.first?.generatedTokens == 1024)
        let partial = try LocalModelDecoder.decode(.omlx, data: Data(#"{"active_models":{"models":[{"id":"m","actual_size":100,"estimated_size":200,"generating":[{"request_id":"a","tokens_per_second":10},{"request_id":"b"}]}]}}"#.utf8))[0]
        assert(!partial.isEstimated && partial.memoryBytes == 100 && partial.liveRate == nil)
        let missing = try LocalModelDecoder.decode(.ollama, data: Data(#"{"models":[{"name":"m","size":-10,"size_vram":-2,"context_length":-1}]}"#.utf8))[0]
        assert(missing.memoryBytes == nil && missing.gpuBytes == nil && missing.contextLength == nil)
        assert(ModelFormatting.rate(.nan) == nil && ModelFormatting.rate(nil) == nil)
        assert(ModelFormatting.rate(42.5) == "42.5" && ModelFormatting.rate(0) == "0.0")
        assert(ModelFormatting.memory(5 * 1_073_741_824, estimated: true) == "≈5.0 GB")
        let empty = try LocalModelDecoder.decode(.ollama, data: Data(#"{"models":[]}"#.utf8))
        assert(empty.isEmpty)
        do {
            _ = try LocalModelDecoder.decode(.omlx, data: Data(#"{"error":"secret server details"}"#.utf8))
            assertionFailure("Malformed response accepted as no models")
        } catch { assert(!error.localizedDescription.contains("secret server")) }
        print("Local model decoder tests passed")
    }
}
