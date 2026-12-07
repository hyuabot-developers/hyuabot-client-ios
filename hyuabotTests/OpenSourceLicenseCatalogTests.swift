//
//  OpenSourceLicenseCatalogTests.swift
//  hyuabotTests
//

@testable import hyuabot
import XCTest

final class OpenSourceLicenseCatalogTests: XCTestCase {
    func testClassifiesLicenseMarkersAndUnknownText() {
        XCTAssertEqual(OpenSourceLicenseKind.classify("Apache License"), .apache2)
        XCTAssertEqual(OpenSourceLicenseKind.classify("Permission is hereby granted"), .mit)
        XCTAssertEqual(OpenSourceLicenseKind.classify("Redistribution and use in source and binary forms"), .bsd3Clause)
        XCTAssertEqual(OpenSourceLicenseKind.classify("This software is provided 'as-is'"), .zlib)
        XCTAssertEqual(OpenSourceLicenseKind.classify("Unknown license"), .other)
    }

    func testClassificationUsesEarliestMarker() {
        XCTAssertEqual(
            OpenSourceLicenseKind.classify("Permission is hereby granted ... Apache License"),
            .mit
        )
    }

    func testGroupsInKindOrderAndSkipsEmptyKinds() {
        let entries = [entry("zlib", "This software is provided 'as-is'"),
                       entry("MIT", "Permission is hereby granted"),
                       entry("Apache", "Apache License"),
                       entry("MIT second", "Permission is hereby granted")]

        let groups = OpenSourceLicenseCatalog.groups(for: entries)

        XCTAssertEqual(groups.map(\.kind), [.apache2, .mit, .zlib])
        XCTAssertEqual(groups.map { $0.licenses.map(\.name) }, [["Apache"], ["MIT", "MIT second"], ["zlib"]])
    }

    func testDisplaySourceRemovesSchemeGitSuffixAndTrailingSlash() {
        XCTAssertEqual(
            OpenSourceLicenseCatalog.displaySource("https://github.com/SnapKit/SnapKit.git"),
            "github.com/SnapKit/SnapKit"
        )
        XCTAssertEqual(OpenSourceLicenseCatalog.displaySource("http://example.com/project/"), "example.com/project")
        XCTAssertEqual(OpenSourceLicenseCatalog.displaySource("github.com/project"), "github.com/project")
    }

    func testFilterWithEmptyOrWhitespaceQueryReturnsAll() {
        let entries = [entry("One", ""), entry("Two", "")]

        XCTAssertEqual(OpenSourceLicenseCatalog.filter(entries, query: ""), entries)
        XCTAssertEqual(OpenSourceLicenseCatalog.filter(entries, query: "  \n"), entries)
    }

    func testBundledLicensesLoadAndGroup() {
        let licenses = OpenSourceLicenseCatalog.load(bundle: .main)

        XCTAssertFalse(licenses.isEmpty)
        XCTAssertEqual(OpenSourceLicenseCatalog.groups(for: licenses).reduce(0) { $0 + $1.licenses.count }, licenses.count)
        XCTAssertEqual(OpenSourceLicenseCatalog.groups(for: licenses).map { $0.licenses.count }, [13, 4, 1, 1])
    }

    // License files are hard-wrapped; the detail screen joins wrapped lines but keeps titles, blank lines,
    // list items and copyright notices on their own lines.
    func testLicenseReflowJoinsWrappedLinesOnly() {
        let text = """
        Apache License
        Version 2.0, January 2004

        "License" shall mean the terms and conditions for use, reproduction,
        and distribution as defined by Sections 1 through 9 of this document.
        * Redistributions of source code must retain the above copyright notice,
          this list of conditions and the following disclaimer.
        * Second item
        Copyright (c) 2015 Someone
        """
        XCTAssertEqual(OpenSourceLicenseDetailVC.reflow(text), """
        Apache License
        Version 2.0, January 2004

        "License" shall mean the terms and conditions for use, reproduction, and distribution as defined by \
        Sections 1 through 9 of this document.
        * Redistributions of source code must retain the above copyright notice, this list of conditions and \
        the following disclaimer.
        * Second item
        Copyright (c) 2015 Someone
        """)
    }

    func testBundledLicenseReflowKeepsEveryWord() {
        for license in OpenSourceLicenseCatalog.load(bundle: .main) {
            let words = { (text: String) in text.split(whereSeparator: \.isWhitespace) }
            XCTAssertEqual(words(OpenSourceLicenseDetailVC.reflow(license.licenseText)), words(license.licenseText), license.name)
        }
    }

    // Company abbreviations at the start of a wrapped line ("Inc.", "Ltd.", "Co.") are not list markers, but
    // numbers, single letters and roman numerals still start their own item.
    func testLicenseReflowJoinsAbbreviationsButKeepsListMarkers() {
        let text = """
        THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS, Example Software,
        Inc. AND CONTRIBUTORS "AS IS" WITHOUT WARRANTY OF ANY KIND WHATSOEVER.
        Permission is granted to use this software under these conditions:
        a) keep this notice in every copy of the software you distribute,
        (iv) keep the list of authors, and do not remove any attribution,
        12. follow the rules of Example Software Co. Ltd. in every copy.
        """
        XCTAssertEqual(OpenSourceLicenseDetailVC.reflow(text), """
        THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS, Example Software, \
        Inc. AND CONTRIBUTORS "AS IS" WITHOUT WARRANTY OF ANY KIND WHATSOEVER. \
        Permission is granted to use this software under these conditions:
        a) keep this notice in every copy of the software you distribute,
        (iv) keep the list of authors, and do not remove any attribution,
        12. follow the rules of Example Software Co. Ltd. in every copy.
        """)
    }

    private func entry(_ name: String, _ licenseText: String) -> OpenSourceLicenseEntry {
        OpenSourceLicenseEntry(name: name, version: "1", source: "source", licenseText: licenseText)
    }
}
