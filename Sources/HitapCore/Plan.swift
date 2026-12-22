/// What to do with one HID service's `UserKeyMapping`.
public enum PlanResult: Equatable, Sendable {
    /// Already correct.
    case noop
    /// Write this complete array.
    case write([Mapping])
    /// Someone else wrote mappings here; hitap leaves the service alone.
    case blocked(foreign: [Mapping])
}

/// Decides the next `UserKeyMapping` for a service.
///
/// - desired: what the config wants now (empty when the rules were removed or on uninstall).
/// - current: what the service has now.
/// - owned: what hitap wrote earlier, so it can be removed safely.
///
/// Entries that hitap neither owns nor wants are foreign. hitap never overwrites
/// foreign entries, because `UserKeyMapping` can only be replaced as a whole.
public func plan(desired: [Mapping], current: [Mapping], owned: [Mapping]) -> PlanResult {
    let foreign = current.filter { !owned.contains($0) && !desired.contains($0) }
    if !foreign.isEmpty { return .blocked(foreign: foreign) }
    if Set(current) == Set(desired) { return .noop }
    return .write(desired)
}
