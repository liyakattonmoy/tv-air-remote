// swiftc -parse-as-library Remote/TextChange.swift tests/text.swift
@main struct T { static func main() {
    var bad = 0
    for (a, b, n, t) in [("", "abc", 0, "abc"), ("abc", "ab", 1, ""), ("abc", "xabc", 3, "xabc"), ("hi 😀", "hi 😁", 1, "😁"), ("cafe", "café", 1, "é"), ("i want", "I want", 6, "I want"), ("same", "same", 0, ""), ("abc", "", 3, "")] {
        let r = textChange(from: a, to: b); if r.erase != n || r.type != t { bad += 1; print("FAIL", a, b, r) }
    }
    print(bad == 0 ? "text: all 8 pass" : "text: \(bad) failed")
} }
