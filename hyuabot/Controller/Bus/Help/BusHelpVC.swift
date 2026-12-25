//
//  BusHelpVC.swift
//  hyuabot
//

import SnapKit
import UIKit

class BusHelpVC: UIViewController {
    private let titleItems: [String.LocalizationValue] = ["bus.help.title1", "bus.help.title2", "bus.help.title3", "bus.help.title4"]
    private let contentItems: [String.LocalizationValue] = [
        "bus.help.content1",
        "bus.help.content2",
        "bus.help.content3",
        "bus.help.content4"
    ]
    private lazy var helpTableView = UITableView().then {
        $0.dataSource = self
        $0.delegate = self
        $0.register(ShuttleHelpItemCell.self, forCellReuseIdentifier: ShuttleHelpItemCell.reuseIdentifier)
        $0.isScrollEnabled = false
        $0.backgroundColor = .clear
        $0.separatorStyle = .none
        $0.rowHeight = UITableView.automaticDimension
        $0.estimatedRowHeight = 100
    }

    private var helpTableHeightConstraint: Constraint?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        logScreenView(.busHelp)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        setupUI()
    }

    /// Same sheet layout as the shuttle help: shared header, cards inset by the sheet gutter.
    private func setupUI() {
        let sheet = HYUSheetView(title: String(localized: "bus.help"), titleIdentifier: "bus.help.title")
        view.addSubview(sheet)
        sheet.contentStack.addArrangedSubview(helpTableView)
        sheet.snp.makeConstraints { $0.edges.equalToSuperview() }
        helpTableView.snp.makeConstraints { make in
            helpTableHeightConstraint = make.height.equalTo(0).constraint
        }
        helpTableView.reloadData()
        view.layoutIfNeeded()
        updateHelpTableHeight()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        updateHelpTableHeight()
    }

    private func updateHelpTableHeight() {
        helpTableView.layoutIfNeeded()
        helpTableHeightConstraint?.update(offset: helpTableView.contentSize.height)
    }
}

extension BusHelpVC: UITableViewDataSource, UITableViewDelegate {
    func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        4
    }

    func numberOfSections(in tableView: UITableView) -> Int {
        1
    }

    func tableView(_ tableView: UITableView, cellForRowAt indexPath: IndexPath) -> UITableViewCell {
        let cell = tableView
            .dequeueReusableCell(withIdentifier: ShuttleHelpItemCell.reuseIdentifier) as? ShuttleHelpItemCell ?? ShuttleHelpItemCell()
        cell.setupUI(title: titleItems[indexPath.row], content: contentItems[indexPath.row])
        return cell
    }
}
