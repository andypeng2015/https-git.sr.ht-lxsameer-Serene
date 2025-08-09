import XCTest
import SwiftTreeSitter
import TreeSitterSerene

final class TreeSitterSereneTests: XCTestCase {
    func testCanLoadGrammar() throws {
        let parser = Parser()
        let language = Language(language: tree_sitter_serene())
        XCTAssertNoThrow(try parser.setLanguage(language),
                         "Error loading Serene grammar")
    }
}
