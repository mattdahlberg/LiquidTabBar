//
//  Item.swift
//  MyXNav
//
//  Created by Matt Dahlberg on 8/21/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
