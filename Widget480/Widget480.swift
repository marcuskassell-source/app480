import WidgetKit
import SwiftUI

struct Entry480: TimelineEntry {
    let date: Date
    let household: Household
    let summary: Summary
}

struct Provider480: TimelineProvider {
    func placeholder(in context: Context) -> Entry480 { make(.sample) }

    func getSnapshot(in context: Context, completion: @escaping (Entry480) -> Void) {
        completion(make(SharedStorage.load() ?? .sample))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Entry480>) -> Void) {
        let entry = make(SharedStorage.load() ?? .sample)
        // Uppdatera strax efter midnatt så att "om N dagar" stämmer
        let next = Calendar.current.nextDate(after: .now,
                                             matching: DateComponents(hour: 0, minute: 5),
                                             matchingPolicy: .nextTime) ?? .now.addingTimeInterval(86_400)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }

    private func make(_ h: Household) -> Entry480 {
        Entry480(date: .now, household: h, summary: Calculator.summary(h))
    }
}

struct Widget480View: View {
    @Environment(\.widgetFamily) private var family
    let entry: Entry480

    private var s: Summary { entry.summary }

    private var nextTitle: String {
        guard let p = s.nextPeriod else { return "Ingen planerad period" }
        let cal = DayMath.cal
        let until = cal.dateComponents([.day], from: cal.startOfDay(for: entry.date), to: cal.startOfDay(for: p.start)).day ?? 0
        let name = p.isDoubleDays ? "Ni" : entry.household.parent(p.parent).name
        return until > 0 ? "\(name) hemma om \(until) dagar" : "\(name) hemma nu"
    }

    private var nextDetail: String {
        guard let p = s.nextPeriod else { return "Öppna 480 för att planera" }
        return "\(p.start.shortDayMonth) · \(DayMath.days(p)) dagar" + (p.appliedAtFK ? "" : " · ej ansökt")
    }

    var body: some View {
        switch family {
        case .accessoryCircular:
            Gauge(value: Double(max(0, s.totalRemaining)), in: 0...Double(Rules.totalDays)) {
                Text("480")
            } currentValueLabel: {
                Text("\(s.totalRemaining)")
            }
            .gaugeStyle(.accessoryCircularCapacity)

        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text(nextTitle).font(.headline).lineLimit(1)
                Text(nextDetail).font(.caption).lineLimit(1)
                Text("\(s.totalRemaining) dagar att planera").font(.caption2).lineLimit(1)
            }

        case .systemMedium:
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("480 · kvar per förälder").font(.caption.weight(.heavy))
                    Spacer()
                    Text(nextTitle).font(.caption.weight(.semibold)).lineLimit(1)
                }
                .foregroundStyle(Theme.muted)
                ForEach(ParentID.allCases) { id in
                    let ps = s.of(id)
                    HStack(spacing: 10) {
                        HStack(spacing: 6) {
                            Circle().fill(Theme.color(id)).frame(width: 9, height: 9)
                            Text(ps.name).font(.footnote.bold()).lineLimit(1)
                        }
                        .frame(width: 72, alignment: .leading)
                        StackedBar(taken: ps.taken, planned: ps.planned, total: ps.allocation,
                                   color: Theme.color(id), light: Theme.light(id), height: 10)
                        Text("\(ps.remaining)").font(.subheadline.weight(.heavy)).monospacedDigit()
                            .frame(width: 34, alignment: .trailing)
                    }
                }
            }
            .foregroundStyle(Theme.ink)

        default:
            VStack(alignment: .leading, spacing: 0) {
                Text("480").font(.caption.weight(.heavy)).foregroundStyle(Theme.muted)
                Spacer()
                Text("\(s.totalRemaining)")
                    .font(.system(size: 44, weight: .heavy))
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                Text("dagar att planera")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(Theme.muted)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .foregroundStyle(Theme.ink)
        }
    }
}

struct Widget480: Widget {
    let kind = "Widget480"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Provider480()) { entry in
            Widget480View(entry: entry)
                .containerBackground(Theme.bg, for: .widget)
        }
        .configurationDisplayName("480")
        .description("Dagar kvar och nästa ledighet.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

@main
struct Widget480Bundle: WidgetBundle {
    var body: some Widget {
        Widget480()
    }
}
