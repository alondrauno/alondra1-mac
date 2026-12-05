import Foundation

/// A JSON value that keeps everything it was given: unknown keys, integers vs. decimals and booleans.
/// Local records are stored as their contract JSON (todo-v1, notes-v1, calendar-v1, tags-v1 …), so a round trip
/// through this app never drops a field another client wrote.
public enum JSONValue: Equatable, Hashable, Sendable {
    case null
    case bool(Bool)
    case int(Int64)
    case double(Double)
    case string(String)
    case array([JSONValue])
    case object([String: JSONValue])

    public static func parse(_ data: Data) throws -> JSONValue {
        try JSONDecoder().decode(JSONValue.self, from: data)
    }

    public static func parse(_ text: String) throws -> JSONValue {
        try parse(Data(text.utf8))
    }

    /// Compact JSON with sorted keys (stable output for storage, hashing and tests).
    public func data(pretty: Bool = false) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = pretty ? [.sortedKeys, .prettyPrinted, .withoutEscapingSlashes] : [.sortedKeys, .withoutEscapingSlashes]
        return (try? encoder.encode(self)) ?? Data("null".utf8)
    }

    public var text: String { String(decoding: data(), as: UTF8.self) }

    public var object: [String: JSONValue]? { if case .object(let o) = self { return o }; return nil }
    public var array: [JSONValue]? { if case .array(let a) = self { return a }; return nil }
    public var string: String? { if case .string(let s) = self { return s }; return nil }
    public var bool: Bool? { if case .bool(let b) = self { return b }; return nil }
    public var int: Int64? {
        switch self {
        case .int(let i): return i
        case .double(let d) where d.rounded() == d && abs(d) < 9e15: return Int64(d)
        default: return nil
        }
    }
    public var double: Double? {
        switch self {
        case .int(let i): return Double(i)
        case .double(let d): return d
        default: return nil
        }
    }
    public var isNull: Bool { if case .null = self { return true }; return false }

    public subscript(key: String) -> JSONValue? {
        get { object?[key] }
        set {
            guard case .object(var o) = self else { return }
            o[key] = newValue
            self = .object(o)
        }
    }

    /// Equal as data: 1 and 1.0 are the same number; absent, null and an empty array are the same "nothing".
    public static func sameValue(_ x: JSONValue?, _ y: JSONValue?) -> Bool {
        func empty(_ v: JSONValue?) -> Bool {
            guard let v else { return true }
            if case .null = v { return true }
            if case .array(let a) = v, a.isEmpty { return true }
            return false
        }
        if empty(x) && empty(y) { return true }
        if let a = x?.double, let b = y?.double, x?.string == nil, y?.string == nil { return a == b }
        switch (x, y) {
        case (.object(let a)?, .object(let b)?):
            return Set(a.keys).union(b.keys).allSatisfy { sameValue(a[$0], b[$0]) }
        case (.array(let a)?, .array(let b)?):
            return a.count == b.count && zip(a, b).allSatisfy { sameValue($0, $1) }
        default:
            return x == y
        }
    }
}

extension JSONValue: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null; return }
        if let b = try? c.decode(Bool.self) { self = .bool(b); return }
        if let i = try? c.decode(Int64.self) { self = .int(i); return }
        if let d = try? c.decode(Double.self) { self = .double(d); return }
        if let s = try? c.decode(String.self) { self = .string(s); return }
        if let a = try? c.decode([JSONValue].self) { self = .array(a); return }
        self = .object(try c.decode([String: JSONValue].self))
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .int(let i): try c.encode(i)
        case .double(let d): try c.encode(d)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }
}

extension JSONValue: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral, ExpressibleByIntegerLiteral,
    ExpressibleByArrayLiteral, ExpressibleByDictionaryLiteral, ExpressibleByNilLiteral, ExpressibleByFloatLiteral {
    public init(stringLiteral value: String) { self = .string(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int64) { self = .int(value) }
    public init(floatLiteral value: Double) { self = .double(value) }
    public init(arrayLiteral elements: JSONValue...) { self = .array(elements) }
    public init(dictionaryLiteral elements: (String, JSONValue)...) {
        self = .object(Dictionary(elements, uniquingKeysWith: { $1 }))
    }
    public init(nilLiteral: ()) { self = .null }
}

public typealias JSONObject = [String: JSONValue]

public extension Dictionary where Key == String, Value == JSONValue {
    func string(_ key: String) -> String? { self[key]?.string }
    func bool(_ key: String) -> Bool? { self[key]?.bool }
    func int(_ key: String) -> Int64? { self[key]?.int }
    func double(_ key: String) -> Double? { self[key]?.double }
    func object(_ key: String) -> JSONObject? { self[key]?.object }
    func array(_ key: String) -> [JSONValue]? { self[key]?.array }

    /// Sets a value, or removes the key when the value is nil (the contract omits null values).
    mutating func put(_ key: String, _ value: JSONValue?) {
        if let value, !value.isNull { self[key] = value } else { removeValue(forKey: key) }
    }
    mutating func put(_ key: String, _ value: String?) { put(key, value.map(JSONValue.string)) }
    mutating func put(_ key: String, _ value: Bool?) { put(key, value.map(JSONValue.bool)) }

    var json: JSONValue { .object(self) }
}
