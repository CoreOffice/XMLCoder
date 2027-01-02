//
//  PropertyWrappersTest.swift
//  XMLCoderTests
//
//  Created by Max Desiatov on 17/08/2022.
//

import Foundation
import XCTest
import XMLCoder

private struct Book: Codable, Equatable {
    @Attribute var id: Int
    @Element var name: String
    @ElementAndAttribute var authorID: Int

    init(id: Int, name: String, authorID: Int) {
        _id = Attribute(id)
        _name = Element(name)
        _authorID = ElementAndAttribute(authorID)
    }
}

private let bookAuthorElementAndAttributeXML =
    """
    <Book id="42" authorID="24">
        <name>The Book</name>
        <authorID>24</authorID>
    </Book>
    """

private let bookAuthorAttributeXML =
    """
    <Book id="42" authorID="24">
        <name>The Book</name>
    </Book>
    """

private let bookAuthorElementXML =
    """
    <Book id="42">
        <authorID>24</authorID>
        <name>The Book</name>
    </Book>
    """

private let book = Book(id: 42, name: "The Book", authorID: 24)

final class PropertyWrappersTest: XCTestCase {
    func testEncode() throws {
        let encoder = XMLEncoder()
        encoder.outputFormatting = .prettyPrinted

        let xml = try String(data: encoder.encode(book), encoding: .utf8)

        XCTAssertEqual(bookAuthorElementAndAttributeXML, xml)
    }

    func testDecode() throws {
        let decoder = XMLDecoder()
        let decodedBookBoth = try decoder.decode(Book.self, from: Data(bookAuthorElementAndAttributeXML.utf8))
        let decodedBookElement = try decoder.decode(Book.self, from: Data(bookAuthorElementXML.utf8))
        let decodedBookAttribute = try decoder.decode(Book.self, from: Data(bookAuthorAttributeXML.utf8))

        XCTAssertEqual(book, decodedBookBoth)
        XCTAssertEqual(book, decodedBookElement)
        XCTAssertEqual(book, decodedBookAttribute)
    }

    func testDecodeOptionalInlinedElementString() throws {
        struct MyTag: Codable, Equatable {
            @Attribute var someother: String
            @Element var value: String?

            init(someother: String, value: String?) {
                _someother = Attribute(someother)
                _value = Element(value)
            }

            enum CodingKeys: String, CodingKey {
                case someother
                case value = ""
            }
        }
        struct Parent: Codable, Equatable {
            let tag: MyTag
        }

        let decoder = XMLDecoder()
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi"/>"#.utf8)),
            MyTag(someother: "hi", value: nil)
        )
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi"></MyTag>"#.utf8)),
            MyTag(someother: "hi", value: nil)
        )
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi">hello</MyTag>"#.utf8)),
            MyTag(someother: "hi", value: "hello")
        )
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi"><![CDATA[hello]]></MyTag>"#.utf8)),
            MyTag(someother: "hi", value: "hello")
        )
        XCTAssertEqual(
            try decoder.decode(Parent.self, from: Data(#"<Parent><tag someother="hi"/></Parent>"#.utf8)),
            Parent(tag: MyTag(someother: "hi", value: nil))
        )
    }

    func testDecodeOptionalInlinedElementInt() throws {
        struct MyTag: Codable, Equatable {
            @Attribute var someother: String
            @Element var value: Int?

            init(someother: String, value: Int?) {
                _someother = Attribute(someother)
                _value = Element(value)
            }

            enum CodingKeys: String, CodingKey {
                case someother
                case value = ""
            }
        }

        let decoder = XMLDecoder()
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi"/>"#.utf8)),
            MyTag(someother: "hi", value: nil)
        )
        XCTAssertEqual(
            try decoder.decode(MyTag.self, from: Data(#"<MyTag someother="hi">42</MyTag>"#.utf8)),
            MyTag(someother: "hi", value: 42)
        )
    }

    func testDecodeOptionalNonInlinedElement() throws {
        struct Container: Codable, Equatable {
            @Attribute var someother: String
            @Element var child: String?

            init(someother: String, child: String?) {
                _someother = Attribute(someother)
                _child = Element(child)
            }
        }

        let decoder = XMLDecoder()
        XCTAssertEqual(
            try decoder.decode(Container.self, from: Data(#"<Container someother="hi"/>"#.utf8)),
            Container(someother: "hi", child: nil)
        )
        XCTAssertEqual(
            try decoder.decode(Container.self, from: Data(#"<Container someother="hi"><child>hello</child></Container>"#.utf8)),
            Container(someother: "hi", child: "hello")
        )
    }

    func testDecodeOptionalInlinedElementWithSiblingChild() throws {
        struct MyTag: Codable, Equatable {
            @Attribute var someother: String
            @Element var value: String?
            var other: String

            enum CodingKeys: String, CodingKey {
                case someother
                case value = ""
                case other
            }
        }
        struct PlainTag: Codable, Equatable {
            @Attribute var someother: String
            var value: String?
            var other: String

            enum CodingKeys: String, CodingKey {
                case someother
                case value = ""
                case other
            }
        }

        let decoder = XMLDecoder()
        let xml = Data(#"<MyTag someother="hi"><other>x</other></MyTag>"#.utf8)
        let plain = try decoder.decode(PlainTag.self, from: xml)
        let wrapped = try decoder.decode(MyTag.self, from: xml)
        XCTAssertNil(plain.value)
        XCTAssertEqual(wrapped.value, plain.value)
    }

    func testEncodeDecodeOptionalInlinedElementNilRoundTrip() throws {
        struct MyTag: Codable, Equatable {
            @Attribute var someother: String
            @Element var value: String?

            init(someother: String, value: String?) {
                _someother = Attribute(someother)
                _value = Element(value)
            }

            enum CodingKeys: String, CodingKey {
                case someother
                case value = ""
            }
        }

        let original = MyTag(someother: "hi", value: nil)
        let encoded = try XMLEncoder().encode(original, withRootKey: "MyTag")
        let decoded = try XMLDecoder().decode(MyTag.self, from: encoded)
        XCTAssertEqual(decoded, original)
        XCTAssertEqual(String(data: encoded, encoding: .utf8), #"<MyTag someother="hi" />"#)
    }
}
