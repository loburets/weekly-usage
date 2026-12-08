import AppKit
import SwiftUI
import Charts

@main
struct WeeklyUsageApp: App {
    @NSApplicationDelegateAdaptor(UsageAppDelegate.self) private var delegate
    @State private var model = UsageModel()

    var body: some Scene {
        MenuBarExtra("ChatGPT Usage", systemImage: "chart.bar.xaxis") {
            UsagePanel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor @Observable
final class UsageModel {
    var snapshot: UsageSnapshot?
    var updatedAt: Date?
    var error: String?
    var refreshing = false

    func refresh() async {
        guard !refreshing else { return }
        refreshing = true
        defer { refreshing = false }
        do {
            snapshot = try await CodexClient.fetch()
            updatedAt = .now
            error = nil
        } catch {
            self.error = (error as? ClientError)?.localizedDescription ?? ClientError.unavailable.localizedDescription
        }
    }
}

struct UsagePanel: View {
    let model: UsageModel
    private let loginItem = LoginItem.shared

    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            HStack {
                Text("ChatGPT Usage").font(.headline)
                Spacer()
                if model.refreshing {
                    ProgressView().controlSize(.small)
                }
                Button {
                    Task { await model.refresh() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(model.refreshing)
                .help("Refresh usage")
                .accessibilityLabel("Refresh usage")
            }

            if let window = model.snapshot?.limits?.weekly {
                TimelineView(.periodic(from: .now, by: 60)) { context in
                    budgetView(WeeklyBudget(window: window, now: context.date))
                }
            } else if model.snapshot != nil {
                Text("The weekly limit is unavailable. Check Usage in ChatGPT settings.")
                    .foregroundStyle(.secondary)
            }

            if let buckets = model.snapshot?.daily?.dailyUsageBuckets, !buckets.isEmpty {
                Divider()
                dailyChart(Array(buckets.sorted { $0.startDate < $1.startDate }.suffix(7)))
            }

            if let error = model.error {
                Text(error).font(.callout).foregroundStyle(.secondary)
            }

            Divider()
            HStack {
                Link("Open ChatGPT Usage", destination: URL(string: "https://chatgpt.com/#settings/usage")!)
                Spacer()
                Menu {
                    if loginItem.status == .requiresApproval {
                        Button("Review Login Item in System Settings") {
                            loginItem.openSettings()
                        }
                    }
                    Button(loginItem.isRegistered ? "Disable Launch at Login" : "Enable Launch at Login") {
                        loginItem.toggle()
                    }
                    Button("Quit Weekly Usage") { NSApplication.shared.terminate(nil) }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .accessibilityLabel("App menu")
            }
            .font(.callout)

            if let message = loginItem.message {
                Text(message).font(.caption).foregroundStyle(.secondary)
            }

            if let updated = model.updatedAt {
                Text("Last updated \(updated.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .frame(width: 350)
        .task {
            loginItem.refreshStatus()
            if Date.now.timeIntervalSince(model.updatedAt ?? .distantPast) >= 60 {
                await model.refresh()
            }
        }
    }

    private func budgetView(_ budget: WeeklyBudget) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Weekly limit · Mon–Fri").font(.subheadline).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline) {
                Text("Remaining \(percent(100 - budget.used))").font(.title2.bold())
                Spacer()
                Text("≈ \(budget.daysLeft.formatted(.number.precision(.fractionLength(1)))) workdays")
                    .font(.callout).monospacedDigit()
            }

            HStack(spacing: 4) {
                ForEach(0..<5) { index in
                    GeometryReader { frame in
                        ZStack(alignment: .leading) {
                            Capsule().fill(.quaternary)
                            Capsule().fill(Color.accentColor)
                                .frame(width: frame.size.width * min(1, max(0, budget.used / 20 - Double(index))))
                        }
                    }
                }
            }
            .frame(height: 8)
            .overlay {
                if let plan = budget.planned {
                    GeometryReader { frame in
                        let position = min(frame.size.width - 1, max(1, frame.size.width * plan / 100))
                        Capsule()
                            .fill(Color.primary)
                            .frame(width: 2, height: 14)
                            .position(x: position, y: frame.size.height / 2)
                    }
                }
            }
            .accessibilityLabel("Used \(percent(budget.used)) of the weekly limit")

            if let plan = budget.planned {
                let difference = budget.used - plan
                let description = abs(difference) < 1 ? "On track" :
                    (difference > 0 ? "Spending faster than planned" : "Spending slower than planned")
                Text(description)
                    .font(.callout.weight(.medium))
                    .foregroundStyle(difference >= 1 ? Color.orange : Color.primary)
                Text("Used \(percent(budget.used)) · Planned \(percent(plan))")
                    .font(.caption).foregroundStyle(.secondary)
            }

            if let reset = budget.reset {
                Text("Resets \(reset.formatted(date: .abbreviated, time: .shortened))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Text("Each segment is 20%. The marker shows planned use.")
                .font(.caption).foregroundStyle(.secondary)
        }
    }

    private func dailyChart(_ days: [DailyUsage]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Daily tokens").font(.subheadline.weight(.medium))
            Chart(days, id: \.startDate) { day in
                BarMark(
                    x: .value("Day", String(day.startDate.suffix(5))),
                    y: .value("Tokens", day.tokens)
                )
                .annotation(position: .top) {
                    Text(day.tokens.formatted(.number.notation(.compactName)))
                        .font(.caption2)
                }
            }
            .chartYAxis(.hidden)
            .frame(height: 90)
        }
    }

    private func percent(_ value: Double) -> String {
        (value / 100).formatted(.percent.precision(.fractionLength(0)))
    }
}
