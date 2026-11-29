public protocol StepExecutor { func executeStep(version: String) }
open class Launcher<T>: StepExecutor {
    public init() {}
    open func executeStep(version: String) {}
}
