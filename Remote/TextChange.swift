import Foundation

/// What to delete and type so that text on the TV goes from `old` to `new`.
func textChange(from old: String, to new: String) -> (erase: Int, type: String) {
    let same = zip(old, new).prefix { $0 == $1 }.count
    return (old.count - same, String(new.dropFirst(same)))
}
