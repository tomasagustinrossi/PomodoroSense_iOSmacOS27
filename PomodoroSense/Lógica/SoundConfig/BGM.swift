//
//  BGM.swift
//  PomodoroSense
//
//  Created by Tomas Rossi on 10/11/2026.
//


import Foundation

enum BGM: String {
    case shop = "shop_theme"
    case owned = "owned_theme"
    case tierBronze = "tier_bronze_theme"
    case tierSilver = "tier_silver_theme"
    case tierGold = "tier_gold_theme"
    
    var fileName: String { rawValue }
}