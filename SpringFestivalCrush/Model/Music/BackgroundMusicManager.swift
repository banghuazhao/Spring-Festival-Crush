//
//  BackgroundMusicManager.swift
//
//  Created by Banghua Zhao on 1/15/20.
//  Copyright © 2020 Banghua Zhao. All rights reserved.
//

import AVFoundation
import SwiftUI

@MainActor
class BackgroundMusicManager {
    private var currentScene: FestivalMusicScene?
    private var players: [AVAudioPlayer] = []
    private var livePlayers: [AVAudioPlayer] = []
    private var fadeTask: Task<Void, Never>?
    private var isFading = false
    private var requestID = 0
    private var duckToken = 0
    private var duckScale: Float = 1

    @AppStorage("isPlayBackgroundMusic") var isPlayBackgroundMusic: Bool = true
    @AppStorage("musicVolume") private var musicVolume: Double = 0.7

    static let shared = BackgroundMusicManager()

    private init() {}

    private var heardVolume: Float {
        Float(min(1, max(0, musicVolume))) * duckScale
    }

    func playDefaultBackgroundMusic() async {
        await play(.journey)
    }

    func play(_ scene: FestivalMusicScene) async {
        await playBackgroundMusic(filename: scene.filename, repeatForever: true, scene: scene)
    }

    func playBackgroundMusic(filename: String, repeatForever: Bool) async {
        await playBackgroundMusic(filename: filename, repeatForever: repeatForever, scene: nil)
    }

    private func playBackgroundMusic(filename: String, repeatForever: Bool, scene: FestivalMusicScene?) async {
        if let scene { currentScene = scene }
        if filename == players.first?.url?.lastPathComponent, players.first?.isPlaying == true {
            applyVolume()
            return
        }

        requestID += 1
        let request = requestID
        guard isPlayBackgroundMusic, musicVolume > 0 else { return }
        guard let resourceUrl = Bundle.main.url(forResource: filename, withExtension: nil) else {
            print("Could not find file: \(filename)")
            return
        }
        guard request == requestID else { return }

        let incoming: AVAudioPlayer
        do {
            incoming = try AVAudioPlayer(contentsOf: resourceUrl)
        } catch {
            print("Could not create audio player!")
            return
        }
        incoming.numberOfLoops = repeatForever ? -1 : 0
        incoming.volume = 0
        incoming.prepareToPlay()
        incoming.play()

        let outgoing = players
        for old in livePlayers where old !== incoming && !outgoing.contains(where: { $0 === old }) {
            old.stop()
        }
        livePlayers.removeAll { old in old !== incoming && !outgoing.contains(where: { $0 === old }) }
        livePlayers.append(incoming)
        players = [incoming]
        fadeTask?.cancel()
        isFading = true
        fadeTask = Task { @MainActor in
            let steps = 12
            for step in 1 ... steps {
                if Task.isCancelled || request != requestID { return }
                let amount = Float(step) / Float(steps)
                incoming.volume = heardVolume * amount
                for old in outgoing where old !== incoming {
                    old.volume = heardVolume * (1 - amount)
                }
                try? await Task.sleep(for: .milliseconds(40))
            }
            guard request == requestID else { return }
            for old in outgoing where old !== incoming {
                old.stop()
                livePlayers.removeAll { $0 === old }
            }
            isFading = false
            incoming.volume = heardVolume
        }
    }

    func stopBackgroundMusic() {
        requestID += 1
        isFading = false
        fadeTask?.cancel()
        fadeTask = nil
        for player in livePlayers { player.stop() }
        livePlayers.removeAll()
        players.removeAll()
    }

    func turnOnBackgroundMusic() async {
        if let currentScene {
            await play(currentScene)
        } else {
            await playDefaultBackgroundMusic()
        }
    }

    func setVolume(_ volume: Float) {
        musicVolume = Double(min(1, max(0, volume)))
        applyVolume()
    }

    /// Drops the bed under a large sting, then eases it back. A newer duck replaces this one.
    func duck(for duration: Duration = .milliseconds(900), scale: Float = 0.42) {
        duckToken += 1
        let token = duckToken
        duckScale = min(1, max(0, scale))
        applyVolume()
        Task { @MainActor in
            try? await Task.sleep(for: duration)
            guard token == duckToken else { return }
            duckScale = 1
            applyVolume()
        }
    }

    private func applyVolume() {
        guard !isFading, let player = players.first else { return }
        player.volume = heardVolume
    }
}
