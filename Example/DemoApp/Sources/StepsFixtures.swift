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
