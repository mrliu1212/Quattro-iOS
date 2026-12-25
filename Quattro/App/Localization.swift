import Foundation

extension Lang {
    private static let table: [String:[String]] = {
        guard let url = Bundle.main.url(forResource: "Interface", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [:] }
        return (try? JSONDecoder().decode([String:[String]].self, from: data)) ?? [:]
    }()
    func t(_ key: String) -> String {
        guard self != .zh, let row = Self.table[key], row.count >= 3 else { return key }
        if self == .de { return row.count > 3 ? row[3] : row[0] }
        return row[self == .en ? 0 : self == .it ? 1 : 2]
    }
}
