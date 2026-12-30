//
//  ZinaApp.swift
//  Zina
//
//  Created by Pascal Cyusa on 12/24/24.
//

import SwiftUI

@main
struct ZinaApp: App {
    @State private var store: PersonStore
    @State private var sky: SkyState

    init() {
        let sky = SkyState()
        #if DEBUG
        // `-sampleSky YES -tab people -proximity YES` opens a throwaway sample sky, for screenshots and tests.
        let launch = UserDefaults.standard
        if launch.bool(forKey: "sampleSky") {
            let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let store = PersonStore(directory: folder)
            store.addSamples()
            sky.tab = launch.string(forKey: "tab").flatMap(SkyState.Tab.init(rawValue:)) ?? .sky
            sky.proximity = launch.bool(forKey: "proximity")
            sky.showsMenu = launch.bool(forKey: "menu")
            let named = launch.string(forKey: "person").flatMap { name in store.people.first { $0.firstName == name } }
            switch launch.string(forKey: "show") {
            case "card": sky.selected = named?.id
            case "move": sky.moving = named?.id
            case "profile": sky.detail = named
            case "edit": sky.editing = named
            default: break
            }
            _store = State(initialValue: store)
            _sky = State(initialValue: sky)
            return
        }
        #endif
        let store = PersonStore()
        store.onChange = { people in Reminders.shared.schedule(people) }
        _store = State(initialValue: store)
        _sky = State(initialValue: sky)
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(sky)
                .preferredColorScheme(.dark)
                .tint(Theme.mint)
        }
    }
}
