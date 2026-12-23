// Compile with QUATTRO_AI_CHECK and run with --test-tutor --test-model-context.
@main
struct DeviceContext {
    static func main() async {
        await Tutor.smokeTest()
    }
}
