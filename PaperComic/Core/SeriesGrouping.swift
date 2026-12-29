//
//  SeriesGrouping.swift
//  Paper Comic Reader
//
//  "Group by Series" for the library grid: which series a comic belongs to, and how an
//  ordered list of comics folds into stacks. Nothing is stored. A comic's series follows from
//  that comic alone, never from what else is in the library, so the same comic always lands in
//  the same place.
//
//  Ported from the iOS app; the Mac adds the cache of names read from titles, because the grid
//  groups again on every update.
//

import Foundation

/// One slot of the library: a comic, or a stack of comics from the same series.
enum LibraryItem: Identifiable {
    case comic(ComicBook)
    case series(SeriesStack)

    /// A stack goes by its first comic, so ids stay unique across the grid either way.
    var id: UUID {
        switch self {
        case .comic(let book):   return book.id
        case .series(let stack): return stack.books[0].id
        }
    }

    var books: [ComicBook] {
        switch self {
        case .comic(let book):   return [book]
        case .series(let stack): return stack.books
        }
    }
}

/// The comics of one series, in reading order. Never empty.
struct SeriesStack {
    let key: String
    let name: String
    let books: [ComicBook]
}

@MainActor
enum SeriesGrouping {

    /// Folds `books` into stacks. A stack stands where its first comic stood, so the library's
    /// sort order carries over; inside it the comics are in issue order. A series with a single
    /// comic stays a plain comic: a stack of one is only an extra click.
    ///
    /// `stacks` holds every series by key, those with one comic included, so an open series page
    /// keeps its content while comics are deleted from it.
    static func group(_ books: [ComicBook]) -> (items: [LibraryItem], stacks: [String: SeriesStack]) {
        var members: [String: [ComicBook]] = [:]
        let keys: [String?] = books.map { book in
            guard let name = seriesName(of: book) else { return nil }
            let key = name.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            members[key, default: []].append(book)
            return key
        }
        let stacks = members.reduce(into: [String: SeriesStack]()) { result, entry in
            let sorted = entry.value.sorted(by: isEarlier)
            // Named after the first issue, so a stray spelling doesn't rename it with the sort order.
            let name = seriesName(of: sorted[0]) ?? entry.key
            result[entry.key] = SeriesStack(key: entry.key, name: name, books: sorted)
        }

        var placed: Set<String> = []
        let items: [LibraryItem] = zip(books, keys).compactMap { book, key in
            guard let key, let stack = stacks[key], stack.books.count > 1 else { return .comic(book) }
            return placed.insert(key).inserted ? .series(stack) : nil
        }
        return (items, stacks)
    }

    /// Issue order within one series. Not `ComicBook.sortsBefore`: that compares the series names
    /// first, and "topolino" next to "Topolino" would split the run in two.
    private static func isEarlier(_ lhs: ComicBook, _ rhs: ComicBook) -> Bool {
        let order = (lhs.issueNumber?.nonEmpty ?? lhs.title)
            .localizedStandardCompare(rhs.issueNumber?.nonEmpty ?? rhs.title)
        return order == .orderedSame ? lhs.dateAdded < rhs.dateAdded : order == .orderedAscending
    }

    /// The series a comic belongs to: what its ComicInfo.xml says, else what its file name says
    /// ("Asterix 05"), else the subfolder of the library folder it sits in.
    static func seriesName(of book: ComicBook) -> String? {
        if let series = book.series?.nonEmpty { return series }
        if let name = seriesName(fromTitle: book.title) { return name }
        guard let path = book.sourceRelativePath else { return nil }
        let folder = (path as NSString).deletingLastPathComponent
        return (folder as NSString).lastPathComponent.nonEmpty
    }

    /// "Asterix 05", "Asterix #5 (1966)", "Asterix T05 - Le Tour de Gaule" → "Asterix". Nil when
    /// the name carries no issue number set apart from the text before it.
    static func seriesName(fromTitle title: String) -> String? {
        if let known = namesByTitle[title] { return known }
        let name = parseSeriesName(fromTitle: title)
        namesByTitle[title] = .some(name)
        return name
    }

    private static var namesByTitle: [String: String?] = [:]

    private static func parseSeriesName(fromTitle title: String) -> String? {
        guard let numbered else { return nil }
        let plain = title.replacingOccurrences(of: "_", with: " ")
            .replacingOccurrences(of: #"\s*[(\[][^)\]]*[)\]]"#, with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces)
        let range = NSRange(plain.startIndex..<plain.endIndex, in: plain)
        guard let match = numbered.firstMatch(in: plain, range: range),
              let name = Range(match.range(at: 1), in: plain) else { return nil }
        return String(plain[name]).nonEmpty
    }

    /// Name, separator, optional "#" or volume word, number, and then either the end or
    /// " - Issue Title". The name has to contain a letter, so "1900" is not a series.
    private static let numbered = try? NSRegularExpression(
        pattern: #"^(.*?\p{L}.*?)(?:[\s,-]+(?:(?:vol|volume|tome|band|bd|nr|no|issue|t|v)\b\.?\s*|[tv](?=\d))?#?|\s*#)\d{1,4}(?:\.\d+)?(?:\s*$|\s*:\s|\s+[-\x{2013}]\s)"#,
        options: .caseInsensitive)
}
