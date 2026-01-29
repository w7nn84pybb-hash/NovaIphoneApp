import Foundation
import SwiftData

enum PlanStatus: String, CaseIterable, Codable {
    case planned = "Planned"
    case bought  = "Bought"
    case sold    = "Sold"
}

@Model
final class NovaAccount {
    var id: UUID
    var name: String
    var startingBalance: Double
    var dailyGoalRate: Double
    var isArchived: Bool
    var createdAt: Date

    init(
        id: UUID = UUID(),
        name: String,
        startingBalance: Double,
        dailyGoalRate: Double = 0.05,
        isArchived: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.startingBalance = startingBalance
        self.dailyGoalRate = dailyGoalRate
        self.isArchived = isArchived
        self.createdAt = createdAt
    }
}

@Model
final class NovaChallenge {
    var id: UUID
    var accountId: UUID
    var title: String
    var targetBalance: Double
    var dailyRate: Double
    var createdAt: Date
    var completedAt: Date?
    var isActive: Bool

    init(
        id: UUID = UUID(),
        accountId: UUID,
        title: String,
        targetBalance: Double,
        dailyRate: Double,
        createdAt: Date = Date(),
        completedAt: Date? = nil,
        isActive: Bool = true
    ) {
        self.id = id
        self.accountId = accountId
        self.title = title
        self.targetBalance = targetBalance
        self.dailyRate = dailyRate
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.isActive = isActive
    }
}

@Model
final class NovaTrade {
    var id: UUID
    var accountId: UUID
    var symbol: String
    var type: String
    var pnl: Double
    var date: Date
    var notes: String
    var strategy: String
    var mood: String
    var imageFilename: String?
    var pricePaid: Double?

    init(
        id: UUID = UUID(),
        accountId: UUID,
        symbol: String,
        type: String,
        pnl: Double,
        date: Date,
        notes: String,
        strategy: String,
        mood: String,
        imageFilename: String? = nil,
        pricePaid: Double? = nil
    ) {
        self.id = id
        self.accountId = accountId
        self.symbol = symbol
        self.type = type
        self.pnl = pnl
        self.date = date
        self.notes = notes
        self.strategy = strategy
        self.mood = mood
        self.imageFilename = imageFilename
        self.pricePaid = pricePaid
    }
}

@Model
final class NovaTradePlan {
    var id: UUID
    var accountId: UUID
    var symbol: String
    var entry: Double
    var stop: Double
    var target: Double
    var thesis: String
    var statusRaw: String
    var createdAt: Date

    // ✅ Requested: store bought/sold info for details view
    var boughtPrice: Double?
    var boughtAt: Date?
    var soldPrice: Double?
    var soldAt: Date?

    init(
        id: UUID = UUID(),
        accountId: UUID,
        symbol: String,
        entry: Double,
        stop: Double,
        target: Double,
        thesis: String,
        status: PlanStatus = .planned,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.accountId = accountId
        self.symbol = symbol
        self.entry = entry
        self.stop = stop
        self.target = target
        self.thesis = thesis
        self.statusRaw = status.rawValue
        self.createdAt = createdAt
    }

    var status: PlanStatus {
        get { PlanStatus(rawValue: statusRaw) ?? .planned }
        set { statusRaw = newValue.rawValue }
    }
}
