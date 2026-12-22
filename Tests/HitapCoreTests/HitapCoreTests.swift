import Foundation
import Testing
@testable import HitapCore

let volUp = Usage(page: 0x0C, usage: 0xE9)
let f5 = Usage(page: 0x07, usage: 0x3E)
let dji = DeviceKey(vid: 0x2CA3, pid: 0x4011)

@Suite struct UsageTests {
    @Test func encodingMatchesUserKeyMapping() {
        #expect(volUp.encoded == 0xC000000E9)
        #expect(f5.encoded == 0x70000003E)
        #expect(Usage(encoded: 0xC000000E9) == volUp)
    }

    @Test func parsesNamesAndRawForms() {
        #expect(Usage.parse("consumer.volume_up") == volUp)
        #expect(Usage.parse("KEY.F5") == f5)
        #expect(Usage.parse("0x7:0x3E") == f5)
        #expect(Usage.parse("0x70000003E") == f5)
        #expect(Usage.parse("key.f13") == Usage(page: 7, usage: 0x68))
        #expect(Usage.parse("key.f24") == Usage(page: 7, usage: 0x73))
        #expect(Usage.parse("key.nope") == nil)
        #expect(Usage.parse("0x3E") == nil) // ambiguous without a page
    }

    @Test func describesWithName() {
        #expect(f5.description == "key.f5")
        #expect(Usage(page: 0xFF, usage: 1).description == "0xFF:0x1")
    }
}

@Suite struct ConfigTests {
    func parse(_ s: String) throws -> Config { try Config.parse(Data(s.utf8)) }

    @Test func parsesDJIExample() throws {
        let c = try parse(#"{"version":1,"rules":[{"name":"Voice","device":{"vid":"0x2CA3","pid":"0x4011"},"from":"consumer.volume_up","to":"key.f5"}]}"#)
        #expect(c.rules.count == 1)
        #expect(c.mappingsByDevice[dji] == [Mapping(src: volUp, dst: f5)])
    }

    @Test func acceptsNumericIDsAndEmptyRules() throws {
        #expect(try parse(#"{"version":1,"rules":[{"device":{"vid":11427,"pid":16401},"from":"key.a","to":"key.b"}]}"#).rules[0].device == dji)
        #expect(try parse(#"{"version":1}"#).rules.isEmpty)
    }

    @Test func rejectsUnknownFields() {
        #expect(throws: ConfigError.self) { try parse(#"{"version":1,"rulez":[]}"#) }
        #expect(throws: ConfigError.self) {
            try parse(#"{"version":1,"rules":[{"device":{"vid":1,"pid":2},"from":"key.a","to":"key.b","too":"x"}]}"#)
        }
    }

    @Test func rejectsBadValues() {
        #expect(throws: ConfigError.self) { try parse(#"{"version":2}"#) }
        #expect(throws: ConfigError.self) { try parse(#"{"version":1,"rules":[{"device":{"vid":1},"from":"key.a","to":"key.b"}]}"#) }
        #expect(throws: ConfigError.self) { try parse(#"{"version":1,"rules":[{"device":{"vid":1,"pid":2},"from":"key.zz","to":"key.b"}]}"#) }
        #expect(throws: ConfigError.self) { try parse("not json") }
    }

    @Test func rejectsConflictingRulesButMergesDuplicates() throws {
        let rule = { (to: String) in #"{"device":{"vid":1,"pid":2},"from":"key.a","to":"\#(to)"}"# }
        #expect(throws: ConfigError.self) { try parse(#"{"version":1,"rules":[\#(rule("key.b")),\#(rule("key.c"))]}"#) }
        let c = try parse(#"{"version":1,"rules":[\#(rule("key.b")),\#(rule("key.b"))]}"#)
        #expect(c.mappingsByDevice[DeviceKey(vid: 1, pid: 2)]?.count == 1)
    }

    @Test func mergesRulesPerDevice() throws {
        let c = try parse(#"{"version":1,"rules":[{"device":{"vid":1,"pid":2},"from":"key.a","to":"key.b"},{"device":{"vid":1,"pid":2},"from":"key.c","to":"key.d"},{"device":{"vid":3,"pid":4},"from":"key.a","to":"key.e"}]}"#)
        #expect(c.mappingsByDevice[DeviceKey(vid: 1, pid: 2)]?.count == 2)
        #expect(c.mappingsByDevice[DeviceKey(vid: 3, pid: 4)]?.count == 1)
    }
}

@Suite struct PlanTests {
    let m = Mapping(src: volUp, dst: f5)
    let other = Mapping(src: Usage(page: 7, usage: 4), dst: Usage(page: 7, usage: 5))

    @Test func writesWhenEmpty() { #expect(plan(desired: [m], current: [], owned: []) == .write([m])) }
    @Test func noopWhenAlreadyLive() { #expect(plan(desired: [m], current: [m], owned: []) == .noop) }
    @Test func adoptsIdenticalExistingMapping() { #expect(plan(desired: [m], current: [m], owned: [m]) == .noop) }
    @Test func blocksForeignMapping() { #expect(plan(desired: [m], current: [other], owned: []) == .blocked(foreign: [other])) }
    @Test func removesOwnMappingWhenRuleDeleted() { #expect(plan(desired: [], current: [m], owned: [m]) == .write([])) }
    @Test func neverClearsForeignOnUninstall() { #expect(plan(desired: [], current: [other], owned: [m]) == .blocked(foreign: [other])) }
    @Test func replacesOwnOldMapping() { #expect(plan(desired: [m], current: [other], owned: [other]) == .write([m])) }
}
