// Fixtures for Tests/IntegrationTests/StepsIntegrationTests.swift: each preview turns green once the
// steps before the capture (--screen "<preview>: tap=…") reach its state, and stays red if they don't.

import SwiftUI

private let green = Color(red: 0, green: 0.8, blue: 0)
private let red = Color(red: 0.8, green: 0, blue: 0)

/// A change made in an animation: without a display it needs no frames to land.
private struct AnimatedTap: View {
    @State private var done = false
    var body: some View {
        Button("Go") { withAnimation(.spring()) { done = true } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background((done ? green : red).ignoresSafeArea())
    }
}

/// The green half moves right in an animation that a GeometryReader starts a frame after the tap.
private struct AnimatedLayout: View {
    @State private var right = false
    var body: some View {
        GeometryReader { g in
            green.frame(width: g.size.width / 2).offset(x: right ? g.size.width / 2 : 0)
        }
        .background(red)
        .ignoresSafeArea()
        .overlay { Button("Go") { withAnimation(.spring()) { right = true } } }
    }
}

/// A menu item that opens an alert with a text field: green once the field holds "go".
private struct MenuAlertType: View {
    @State private var asking = false
    @State private var name = ""
    var body: some View {
        Menu("Options") { Button("Rename") { asking = true } }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background((name == "go" ? green : red).ignoresSafeArea())
            .alert("Rename", isPresented: $asking) {
                TextField("Name", text: $name)
                Button("OK") { }
            }
    }
}

/// A context menu inside a ScrollView, whose content accessibility does not list: a point reaches it.
private struct ContextMenuInScroll: View {
    @State private var done = false
    var body: some View {
        ScrollView {
            Text("Hold")
                .frame(width: 200, height: 200)
                .background(.white)
                .contextMenu { Button("Turn green") { done = true } }
                .padding(.top, 200)
                .frame(maxWidth: .infinity)
        }
        .background((done ? green : red).ignoresSafeArea())
    }
}

/// Two controls with one label: "#2" picks the lower one.
private struct SecondMatch: View {
    @State private var picked = 0
    var body: some View {
        VStack(spacing: 80) {
            Button("Pick") { picked = 1 }
            Button("Pick") { picked = 2 }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background((picked == 2 ? green : red).ignoresSafeArea())
    }
}

/// A button that comes up 3 seconds after the screen: a step waits for it.
private struct LateButton: View {
    @State private var ready = false
    @State private var done = false
    var body: some View {
        ZStack {
            if ready { Button("Ready") { done = true } }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background((done ? green : red).ignoresSafeArea())
        .task {
            try? await Task.sleep(nanoseconds: 3_000_000_000)
            ready = true
        }
    }
}

/// "Go" is on screen at once but disabled for 2 s, like a Next button that waits for its content.
private struct LateEnabledButton: View {
    @State private var ready = false
    @State private var done = false
    var body: some View {
        Button("Go") { done = true }
            .disabled(!ready)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background((done ? green : red).ignoresSafeArea())
            .task {
                try? await Task.sleep(nanoseconds: 2_000_000_000)
                ready = true
            }
    }
}

#Preview("Steps-animated-tap") { AnimatedTap() }
#Preview("Steps-animated-layout") { AnimatedLayout() }
#Preview("Steps-sheet") { Color.gray.sheet(isPresented: .constant(true)) { AnimatedTap() } }
#Preview("Steps-cover") { Color.gray.fullScreenCover(isPresented: .constant(true)) { AnimatedTap() } }
#Preview("Steps-menu-alert-type") { MenuAlertType() }
#Preview("Steps-context-menu-point") { ContextMenuInScroll() }
#Preview("Steps-second-match") { SecondMatch() }
#Preview("Steps-wait") { LateButton() }
#Preview("Steps-wait-enabled") { LateEnabledButton() }

// MARK: - Matrix: every step on SwiftUI and UIKit controls in their containers (testMatrix)

extension View {
    /// Fills the screen red, or green once `done`.
    func probe(_ done: Bool) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity).background((done ? green : red).ignoresSafeArea())
    }
}

private struct Tap: View {
    @State private var done = false
    var body: some View { Button("Go") { done = true }.probe(done) }
}

/// "Go" pinned to the bottom, like a Continue button.
private struct BottomTap: View {
    @State private var done = false
    var body: some View {
        Color.clear.probe(done).safeAreaInset(edge: .bottom) { Button("Go") { done = true }.buttonStyle(.borderedProminent) }
    }
}

private struct ToolbarTap: View {
    @State private var done = false
    var body: some View { Color.clear.probe(done).toolbar { Button("Go") { done = true } } }
}

private struct ToolbarMenu: View {
    @State private var done = false
    var body: some View { Color.clear.probe(done).toolbar { Menu("More") { Button("Turn green") { done = true } } } }
}

private struct ToolbarLateEnabled: View {
    @State private var ready = false
    @State private var done = false
    var body: some View {
        Color.clear.probe(done)
            .toolbar { Button("Next") { done = true }.disabled(!ready) }
            .task { try? await Task.sleep(nanoseconds: 2_000_000_000); ready = true }
    }
}

private struct ListRows: View {
    var context = false
    @State private var done = false
    var body: some View {
        List(1...8, id: \.self) { n in
            Group {
                if context {
                    Text("Row \(n)").contextMenu { Button("Turn green") { done = true } }
                } else {
                    Button("Row \(n)") { if n == 6 { done = true } }
                }
            }
            .listRowBackground(Color.clear)
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .probe(done)
    }
}

/// A button 300 points down a ScrollView, at 201,460 on a 402-point-wide iPhone.
private struct ScrollPoint: View {
    @State private var done = false
    @State private var missed = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                // Right above the target: a tap at the point must reach only the button under it.
                Button { missed = true } label: { Text("Miss").frame(width: 200, height: 200).background(.yellow) }
                Button { done = true } label: { Text("Go").frame(width: 200, height: 200).background(.white) }
            }
            .padding(.top, 100)
            // Room to scroll (Steps-SwiftUI-scroll-label).
            .padding(.bottom, 1000)
            .frame(maxWidth: .infinity)
        }
        .probe(done && !missed)
    }
}

private struct ContextPlain: View {
    @State private var done = false
    var body: some View {
        Text("Hold").frame(width: 200, height: 200).background(.white)
            .contextMenu { Button("Turn green") { done = true } }
            .probe(done)
    }
}

private struct Dialog: View {
    var alert = false
    @State private var asking = false
    @State private var done = false
    var body: some View {
        let ask = Button("Ask") { asking = true }
        Group {
            if alert {
                ask.alert("Sure?", isPresented: $asking) { Button("Yes") { done = true }; Button("No", role: .cancel) { } }
            } else {
                ask.confirmationDialog("Sure?", isPresented: $asking) { Button("Yes") { done = true } }
            }
        }
        .probe(done)
    }
}

private struct Field: View {
    @State private var text = ""
    var body: some View { TextField("Name", text: $text).textFieldStyle(.roundedBorder).padding(40).probe(text == "go") }
}

private struct ToggleProbe: View {
    @State private var on = false
    var body: some View { Toggle("Switch", isOn: $on).padding(40).probe(on) }
}

private struct Segmented: View {
    @State private var pick = 0
    var body: some View {
        Picker("Pick", selection: $pick) { Text("A").tag(0); Text("B").tag(1) }.pickerStyle(.segmented).padding(40).probe(pick == 1)
    }
}

private struct Present: View {
    var cover = false
    @State private var shown = false
    var body: some View {
        let show = Button("Show") { shown = true }.probe(false)
        if cover { show.fullScreenCover(isPresented: $shown) { green.ignoresSafeArea() } }
        else { show.sheet(isPresented: $shown) { green.ignoresSafeArea() } }
    }
}

private struct SwiftUIHostsUIButton: UIViewRepresentable {
    @Binding var done: Bool
    func makeUIView(context: Context) -> UIButton {
        UIButton(configuration: .filled(), primaryAction: UIAction(title: "Go") { _ in done = true })
    }
    func updateUIView(_ view: UIButton, context: Context) {}
}

private struct UIButtonInSwiftUI: View {
    @State private var done = false
    var body: some View { SwiftUIHostsUIButton(done: $done).fixedSize().probe(done) }
}

/// A card that takes a tap through `.onTapGesture` on its stack, not a Button: the tap names a text in it.
private struct TapGestureCard: View {
    @State private var done = false
    var body: some View {
        VStack {
            Image(systemName: "star")
            Text("Card")
            Text("Subtitle")
        }
        .frame(width: 200, height: 200).background(.white)
        .contentShape(Rectangle())
        .onTapGesture { done = true }
        .probe(done)
    }
}

/// The same card inside a ScrollView, under a card that must not take the tap.
private struct TapGestureInScroll: View {
    @State private var done = false
    @State private var missed = false
    var body: some View {
        ScrollView {
            VStack(spacing: 0) {
                Text("Miss").frame(width: 200, height: 200).background(.yellow).onTapGesture { missed = true }
                Text("Card").frame(width: 200, height: 200).background(.white).onTapGesture { done = true }
            }
            .padding(.top, 100)
            .frame(maxWidth: .infinity)
        }
        .probe(done && !missed)
    }
}

private struct CardStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.frame(width: 200, height: 200).background(.white).opacity(configuration.isPressed ? 0.5 : 1)
    }
}

/// A Button with its own style, and an icon-only one named by its accessibility label.
private struct StyledButtons: View {
    var icon = false
    @State private var done = false
    var body: some View {
        Group {
            if icon {
                Button { done = true } label: { Image(systemName: "plus").font(.largeTitle) }.accessibilityLabel("Add")
            } else {
                Button("Go") { done = true }.buttonStyle(CardStyle())
            }
        }
        .probe(done)
    }
}

#Preview("Steps-SwiftUI-nav-button") {
    NavigationStack(path: .constant([1])) { Color.gray.navigationDestination(for: Int.self) { _ in Tap() } }
}
#Preview("Steps-SwiftUI-nav-link") {
    NavigationStack { NavigationLink("Open") { green.ignoresSafeArea() }.probe(false) }
}
#Preview("Steps-SwiftUI-toolbar") { NavigationStack { ToolbarTap() } }
#Preview("Steps-SwiftUI-toolbar-menu") { NavigationStack { ToolbarMenu() } }
#Preview("Steps-SwiftUI-toolbar-wait-enabled") { NavigationStack { ToolbarLateEnabled() } }
#Preview("Steps-SwiftUI-tab-button") {
    TabView {
        Tap().tabItem { Label("First", systemImage: "1.circle") }
        Color.gray.tabItem { Label("Second", systemImage: "2.circle") }
    }
}
#Preview("Steps-SwiftUI-tab-switch") {
    TabView {
        red.ignoresSafeArea().tabItem { Label("First", systemImage: "1.circle") }
        green.ignoresSafeArea().tabItem { Label("Second", systemImage: "2.circle") }
    }
}
#Preview("Steps-SwiftUI-cover-over-tab") {
    TabView { Color.gray.tabItem { Label("First", systemImage: "1.circle") } }
        .fullScreenCover(isPresented: .constant(true)) { BottomTap() }
}
#Preview("Steps-SwiftUI-sheet-bottom") { Color.gray.sheet(isPresented: .constant(true)) { BottomTap() } }
#Preview("Steps-SwiftUI-sheet-field") { Color.gray.sheet(isPresented: .constant(true)) { Field() } }
#Preview("Steps-SwiftUI-sheet-wait") { Color.gray.sheet(isPresented: .constant(true)) { LateButton() } }
#Preview("Steps-SwiftUI-list-row") { ListRows() }
#Preview("Steps-SwiftUI-list-context") { ListRows(context: true) }
#Preview("Steps-SwiftUI-scroll-point") { ScrollPoint() }
#Preview("Steps-SwiftUI-scroll-label") { ScrollPoint() }
#Preview("Steps-SwiftUI-context") { ContextPlain() }
#Preview("Steps-SwiftUI-dialog") { Dialog() }
#Preview("Steps-SwiftUI-alert") { Dialog(alert: true) }
#Preview("Steps-SwiftUI-field") { Field() }
#Preview("Steps-SwiftUI-toggle") { ToggleProbe() }
#Preview("Steps-SwiftUI-segmented") { Segmented() }
#Preview("Steps-SwiftUI-present-sheet") { Present() }
#Preview("Steps-SwiftUI-present-cover") { Present(cover: true) }
#Preview("Steps-SwiftUI-uibutton") { UIButtonInSwiftUI() }
#Preview("Steps-SwiftUI-tap-gesture") { TapGestureCard() }
#Preview("Steps-SwiftUI-tap-gesture-scroll") { TapGestureInScroll() }
#Preview("Steps-SwiftUI-tap-gesture-scroll-label") { TapGestureInScroll() }
#Preview("Steps-SwiftUI-button-style") { StyledButtons() }
#Preview("Steps-SwiftUI-icon-button") { StyledButtons(icon: true) }

// UIKit

private let uiGreen = UIColor(red: 0, green: 0.8, blue: 0, alpha: 1)
private let uiRed = UIColor(red: 0.8, green: 0, blue: 0, alpha: 1)

/// A screen that is red, or green once `done`; `setup` adds its controls.
private class Probe: UIViewController {
    var setup: (Probe) -> Void
    var done = false { didSet { view.backgroundColor = done ? uiGreen : uiRed } }
    init(_ title: String? = nil, setup: @escaping (Probe) -> Void = { _ in }) {
        self.setup = setup
        super.init(nibName: nil, bundle: nil)
        self.title = title
        tabBarItem = UITabBarItem(title: title, image: UIImage(systemName: "circle"), tag: 0)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = uiRed
        setup(self)
    }
    func button(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        UIButton(configuration: .filled(), primaryAction: UIAction(title: title) { _ in action() })
    }
    /// Adds views in a column at the center, or at the bottom of the safe area.
    func add(_ views: [UIView], bottom: Bool = false) {
        let stack = UIStackView(arrangedSubviews: views)
        stack.axis = .vertical
        stack.spacing = 80
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            bottom ? stack.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -16)
                   : stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
        ])
    }
    @objc func goTarget() { done = true }
    @objc func switched(_ s: UISwitch) { done = s.isOn }
    @objc func segment(_ s: UISegmentedControl) { done = s.selectedSegmentIndex == 1 }
    @objc func edited(_ f: UITextField) { done = f.text == "go" }
}

extension Probe: UIContextMenuInteractionDelegate {
    func contextMenuInteraction(_ i: UIContextMenuInteraction, configurationForMenuAtLocation l: CGPoint) -> UIContextMenuConfiguration? {
        UIContextMenuConfiguration(actionProvider: { _ in UIMenu(children: [UIAction(title: "Turn green") { _ in self.done = true }]) })
    }
}

private func greenScreen() -> UIViewController {
    let vc = UIViewController()
    vc.view.backgroundColor = uiGreen
    return vc
}

/// Shows `root` and presents `child` over it, as a screen that opens with a modal does.
private final class Presenting: UIViewController {
    let root: UIViewController, child: UIViewController
    init(_ root: UIViewController, presents child: UIViewController, style: UIModalPresentationStyle) {
        self.root = root; self.child = child
        super.init(nibName: nil, bundle: nil)
        child.modalPresentationStyle = style
    }
    required init?(coder: NSCoder) { fatalError() }
    override func viewDidLoad() {
        super.viewDidLoad()
        addChild(root)
        root.view.frame = view.bounds
        root.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(root.view)
        root.didMove(toParent: self)
    }
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        if presentedViewController == nil { present(child, animated: false) }
    }
}

private func tabs(_ first: UIViewController, _ second: UIViewController = Probe("Second")) -> UITabBarController {
    first.tabBarItem = UITabBarItem(title: "First", image: UIImage(systemName: "1.circle"), tag: 0)
    second.tabBarItem = UITabBarItem(title: "Second", image: UIImage(systemName: "2.circle"), tag: 1)
    let tabs = UITabBarController()
    tabs.viewControllers = [first, second]
    return tabs
}

private func tapGo() -> Probe { Probe { p in p.add([p.button("Go") { p.done = true }]) } }

private final class TableProbe: Probe, UITableViewDataSource, UITableViewDelegate {
    var context = false
    override func viewDidLoad() {
        super.viewDidLoad()
        let table = UITableView(frame: view.bounds, style: .plain)
        table.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        table.backgroundColor = .clear
        table.dataSource = self
        table.delegate = self
        view.addSubview(table)
    }
    func tableView(_ t: UITableView, numberOfRowsInSection s: Int) -> Int { 8 }
    func tableView(_ t: UITableView, cellForRowAt path: IndexPath) -> UITableViewCell {
        let cell = UITableViewCell()
        var content = cell.defaultContentConfiguration()
        content.text = "Row \(path.row + 1)"
        cell.contentConfiguration = content
        cell.backgroundColor = .clear
        return cell
    }
    func tableView(_ t: UITableView, didSelectRowAt path: IndexPath) { if path.row == 5 { done = true } }
    func tableView(_ t: UITableView, contextMenuConfigurationForRowAt path: IndexPath, point: CGPoint) -> UIContextMenuConfiguration? {
        guard context else { return nil }
        return UIContextMenuConfiguration(actionProvider: { _ in UIMenu(children: [UIAction(title: "Turn green") { _ in self.done = true }]) })
    }
}

private final class CollectionProbe: Probe, UICollectionViewDataSource, UICollectionViewDelegate {
    override func viewDidLoad() {
        super.viewDidLoad()
        var config = UICollectionLayoutListConfiguration(appearance: .plain)
        config.backgroundColor = .clear
        let list = UICollectionView(frame: view.bounds, collectionViewLayout: UICollectionViewCompositionalLayout.list(using: config))
        list.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        list.backgroundColor = .clear
        list.register(UICollectionViewListCell.self, forCellWithReuseIdentifier: "cell")
        list.dataSource = self
        list.delegate = self
        view.addSubview(list)
    }
    func collectionView(_ c: UICollectionView, numberOfItemsInSection s: Int) -> Int { 8 }
    func collectionView(_ c: UICollectionView, cellForItemAt path: IndexPath) -> UICollectionViewCell {
        let cell = c.dequeueReusableCell(withReuseIdentifier: "cell", for: path) as! UICollectionViewListCell
        var content = cell.defaultContentConfiguration()
        content.text = "Item \(path.item + 1)"
        cell.contentConfiguration = content
        cell.backgroundConfiguration = .clear()
        return cell
    }
    func collectionView(_ c: UICollectionView, didSelectItemAt path: IndexPath) { if path.item == 5 { done = true } }
}

/// A button 300 points down a UIScrollView, at 201,460 on a 402-point-wide iPhone.
private func scrollPoint() -> Probe {
    Probe { p in
        let scroll = UIScrollView(frame: p.view.bounds)
        scroll.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        let b = UIButton(type: .system, primaryAction: UIAction(title: "Go") { _ in p.done = true })
        b.backgroundColor = .white
        b.frame = CGRect(x: 101, y: 300, width: 200, height: 200)
        scroll.addSubview(b)
        scroll.contentSize = CGSize(width: 402, height: 1200)
        p.view.addSubview(scroll)
    }
}

private func alert(_ style: UIAlertController.Style, field: Bool = false) -> Probe {
    Probe { p in
        p.add([p.button("Ask") {
            let a = UIAlertController(title: "Sure?", message: nil, preferredStyle: style)
            if field { a.addTextField() }
            a.addAction(UIAlertAction(title: field ? "OK" : "Yes", style: .default) { _ in p.done = !field || a.textFields?.first?.text == "go" })
            if !field { a.addAction(UIAlertAction(title: "No", style: .cancel)) }
            p.present(a, animated: true)
        }])
    }
}

#Preview("Steps-UIKit-button") { tapGo() }
#Preview("Steps-UIKit-button-target") {
    Probe { p in
        let b = UIButton(type: .system)
        b.setTitle("Go", for: .normal)
        b.addTarget(p, action: #selector(Probe.goTarget), for: .touchUpInside)
        p.add([b])
    }
}
#Preview("Steps-UIKit-second") { Probe { p in p.add([p.button("Pick") { }, p.button("Pick") { p.done = true }]) } }
#Preview("Steps-UIKit-bar-item") {
    UINavigationController(rootViewController: Probe("Bar") { p in
        p.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Go", primaryAction: UIAction { _ in p.done = true })
    })
}
#Preview("Steps-UIKit-bar-menu") {
    UINavigationController(rootViewController: Probe("Bar") { p in
        p.navigationItem.rightBarButtonItem = UIBarButtonItem(title: "More", menu: UIMenu(children: [UIAction(title: "Turn green") { _ in p.done = true }]))
    })
}
#Preview("Steps-UIKit-button-menu") {
    Probe { p in
        let b = UIButton(configuration: .filled())
        b.setTitle("More", for: .normal)
        b.menu = UIMenu(children: [UIAction(title: "Turn green") { _ in p.done = true }])
        b.showsMenuAsPrimaryAction = true
        p.add([b])
    }
}
#Preview("Steps-UIKit-nav-pushed") {
    let nav = UINavigationController()
    nav.viewControllers = [Probe("Root"), tapGo()]
    return nav
}
#Preview("Steps-UIKit-push") {
    UINavigationController(rootViewController: Probe("Root") { p in
        p.add([p.button("Open") { p.navigationController?.pushViewController(greenScreen(), animated: true) }])
    })
}
#Preview("Steps-UIKit-present") { Probe { p in p.add([p.button("Show") { p.present(greenScreen(), animated: true) }]) } }
#Preview("Steps-UIKit-tab-switch") { tabs(Probe(), greenScreen()) }
#Preview("Steps-UIKit-tab-button") { tabs(tapGo()) }
#Preview("Steps-UIKit-modal-sheet") { Presenting(Probe(), presents: tapGo(), style: .pageSheet) }
#Preview("Steps-UIKit-modal-cover-bottom") {
    Presenting(Probe(), presents: Probe { p in p.add([p.button("Go") { p.done = true }], bottom: true) }, style: .fullScreen)
}
#Preview("Steps-UIKit-cover-over-tab") {
    Presenting(tabs(Probe()), presents: Probe { p in p.add([p.button("Go") { p.done = true }], bottom: true) }, style: .fullScreen)
}
#Preview("Steps-UIKit-table-row") { TableProbe() }
#Preview("Steps-UIKit-table-context") {
    let t = TableProbe()
    t.context = true
    return t
}
#Preview("Steps-UIKit-collection-cell") { CollectionProbe() }
#Preview("Steps-UIKit-scroll-point") { scrollPoint() }
#Preview("Steps-UIKit-context") {
    Probe { p in
        let label = UILabel()
        label.text = "Hold"
        label.textAlignment = .center
        label.backgroundColor = .white
        label.isUserInteractionEnabled = true
        label.addInteraction(UIContextMenuInteraction(delegate: p))
        label.widthAnchor.constraint(equalToConstant: 200).isActive = true
        label.heightAnchor.constraint(equalToConstant: 200).isActive = true
        p.add([label])
    }
}
#Preview("Steps-UIKit-alert") { alert(.alert) }
#Preview("Steps-UIKit-action-sheet") { alert(.actionSheet) }
#Preview("Steps-UIKit-alert-field") { alert(.alert, field: true) }
#Preview("Steps-UIKit-field") {
    Probe { p in
        let f = UITextField()
        f.borderStyle = .roundedRect
        f.placeholder = "Name"
        f.widthAnchor.constraint(equalToConstant: 300).isActive = true
        f.addTarget(p, action: #selector(Probe.edited), for: .editingChanged)
        p.add([f])
    }
}
#Preview("Steps-UIKit-wait") {
    Probe { p in
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { p.add([p.button("Ready") { p.done = true }]) }
    }
}
#Preview("Steps-UIKit-wait-enabled") {
    Probe { p in
        let b = p.button("Go") { p.done = true }
        b.isEnabled = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 2) { b.isEnabled = true }
        p.add([b])
    }
}
#Preview("Steps-UIKit-switch") {
    Probe { p in
        let s = UISwitch()
        s.accessibilityLabel = "Switch"
        s.addTarget(p, action: #selector(Probe.switched), for: .valueChanged)
        p.add([s])
    }
}
#Preview("Steps-UIKit-segmented") {
    Probe { p in
        let s = UISegmentedControl(items: ["A", "B"])
        s.selectedSegmentIndex = 0
        s.addTarget(p, action: #selector(Probe.segment), for: .valueChanged)
        p.add([s])
    }
}
/// Segments as wide as their titles: "B" is not where equal widths would put it.
#Preview("Steps-UIKit-segmented-by-content") {
    Probe { p in
        let s = UISegmentedControl(items: ["A much longer first segment", "B", "C"])
        s.apportionsSegmentWidthsByContent = true
        s.selectedSegmentIndex = 0
        s.addTarget(p, action: #selector(Probe.segment), for: .valueChanged)
        p.add([s])
    }
}
#Preview("Steps-UIKit-animated") {
    Probe { p in p.add([p.button("Go") { UIView.animate(withDuration: 0.5) { p.done = true } }]) }
}
#Preview("Steps-UIKit-hosting") { UINavigationController(rootViewController: UIHostingController(rootView: Tap())) }
