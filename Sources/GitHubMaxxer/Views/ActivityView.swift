import GitHubMaxxerCore
import HammertimeUI
import SwiftUI

struct ActivityView: View {
  @Environment(AppModel.self) private var model
  let filter: ActivityFilter
  let title: String
  let search: String
  @State private var page = 0
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  private var tint: Color { model.colour(for: filter)?.color ?? .primary }

  private var interval: DateInterval { Activity.page(page, endingAt: model.now) }

  private func days(in pulls: [MergedPullRequest]) -> [(day: Date, pulls: [MergedPullRequest])] {
    let interval = interval
    let pulls = pulls.filter { pull in
      guard !search.isEmpty else {
        return pull.mergedAt >= interval.start && pull.mergedAt < interval.end
      }
      return pull.title.localizedCaseInsensitiveContains(search)
        || pull.repository.nameWithOwner.localizedCaseInsensitiveContains(search)
        || "#\(pull.number)".contains(search)
    }
    return Dictionary(grouping: pulls) { Calendar.current.startOfDay(for: $0.mergedAt) }
      .sorted { $0.key > $1.key }
      .map { (day: $0.key, pulls: $0.value) }
  }

  var body: some View {
    let pulls = model.pullRequests(for: filter)
    let summary = progress(pulls).padding(.top, Spacing.xLarge).padding(.bottom, Spacing.xxLarge)
    let entries = log(days(in: pulls)).padding(.vertical, Spacing.large).id("log")
    return GeometryReader { viewport in
      ScrollViewReader { proxy in
        ScrollView {
          VStack(spacing: 0) {
            PageTitle(title).padding(.top, Spacing.xLarge)
            summary
            entries
            Spacer(minLength: 0)
            if search.isEmpty { pager(proxy).padding(.bottom, Spacing.xLarge) }
          }
          .padding(.horizontal, Spacing.xxLarge)
          .frame(maxWidth: model.countsOnly ? 860 : 960, minHeight: viewport.size.height)
          .frame(maxWidth: .infinity)
        }
      }
    }
  }

  @ViewBuilder
  private func progress(_ pulls: [MergedPullRequest]) -> some View {
    if model.countsOnly { tally(pulls) } else { targets(pulls) }
  }

  private func targets(_ pulls: [MergedPullRequest]) -> some View {
    HStack(alignment: .top, spacing: Spacing.xxxLarge) {
      today(standing(.day, in: pulls)).frame(maxWidth: .infinity, alignment: .leading)
      VStack(alignment: .leading, spacing: Spacing.xLarge) {
        ForEach([GoalPeriod.week, .month]) { period in
          self.period(period, standing(period, in: pulls))
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }

  private func tally(_ pulls: [MergedPullRequest]) -> some View {
    let days = Heatmap.visible(Activity.days(Activity.historyDays, of: pulls, endingAt: model.now))
    let best = days.busiest
    return TallyLayout {
      countTally(
        model.countWindow.title, model.countWindow.pullRequests(in: pulls, now: model.now))
      HStack { Divider() }
      countTally(
        best.map { String(localized: "Most productive · \(dayLabel($0.date))") }
          ?? String(localized: "Most productive"), best?.pullRequests ?? [])
      HStack { Divider() }
      Heatmap(days: days, hammerDay: best)
    }
  }

  private func countTally(_ title: String, _ pulls: [MergedPullRequest]) -> some View {
    let count = pulls.count
    let split = self.split(pulls)
    return tallyColumn(title) {
      HStack(alignment: .lastTextBaseline, spacing: Spacing.medium) {
        Text(padded(count)).font(.counter).fixedSize()
        if !split.isEmpty {
          Grid(
            alignment: .leading, horizontalSpacing: Spacing.small, verticalSpacing: Spacing.xxSmall
          ) {
            ForEach(Array(split.enumerated()), id: \.offset) { _, row in
              GridRow {
                Text(row.title).lineLimit(1).truncationMode(.tail)
                Text(String(row.count)).fixedSize().gridColumnAlignment(.trailing)
              }
            }
          }
          .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      String(localized: "\(title): \(pullCount(count)) merged")
        + split.map { ". \($0.title): \($0.count)" }.joined())
  }

  private func tallyColumn(_ title: String, @ViewBuilder content: () -> some View) -> some View {
    VStack(alignment: .leading, spacing: 0) {
      Eyebrow(title).lineLimit(1)
      Spacer(minLength: Spacing.large)
      content()
    }
  }

  private func split(_ pulls: [MergedPullRequest]) -> [(title: String, count: Int)] {
    var rows: [(title: String, count: Int)]
    if filter == .all {
      rows = model.workspaces.map {
        (title: model.title(for: $0), count: model.pullRequests(for: $0, in: pulls).count)
      }
    } else {
      rows = Dictionary(grouping: pulls, by: \.repository.nameWithOwner).values
        .map { (title: $0[0].repository.name, count: $0.count) }
        .sorted { $0.count != $1.count ? $0.count > $1.count : $0.title < $1.title }
    }
    let attributed = rows.map(\.count).reduce(0, +)
    if rows.count + (pulls.count > attributed ? 1 : 0) > 3 {
      rows = rows.enumerated()
        .sorted {
          $0.element.count != $1.element.count
            ? $0.element.count > $1.element.count : $0.offset < $1.offset
        }
        .prefix(2).map(\.element)
    }
    let other = pulls.count - rows.map(\.count).reduce(0, +)
    let split = rows + (other > 0 ? [(title: String(localized: "Other"), count: other)] : [])
    return split.count > (filter == .all ? 1 : 0) ? split : []
  }

  private func standing(_ period: GoalPeriod, in pulls: [MergedPullRequest]) -> Standing {
    let current = period.pullRequests(in: pulls, now: model.now)
    return Standing(
      progress: GoalProgress(count: current.count, target: model.goals(for: filter)[period]),
      shares: shares(period, in: pulls),
      isReached: model.isReached(period, in: current, filter: filter))
  }

  private func shares(_ period: GoalPeriod, in pulls: [MergedPullRequest]) -> [MeterShare] {
    guard filter == .all else { return [] }
    let workspaces = model.workspaces.map { workspace in
      MeterShare(
        id: workspace, title: model.title(for: workspace),
        count: period.count(in: model.pullRequests(for: workspace), now: model.now),
        target: model.goals(for: workspace)[period],
        color: model.colour(for: workspace)?.color ?? .primary)
    }
    let other = period.count(in: pulls, now: model.now) - workspaces.map(\.count).reduce(0, +)
    return
      (workspaces
      + [
        MeterShare(
          id: "other", title: String(localized: "Other"), count: other, target: 0,
          color: .secondary)
      ])
      .filter { $0.count > 0 || $0.target > 0 }
  }

  private func pace(_ period: GoalPeriod, _ progress: GoalProgress) -> Int? {
    period == .day || progress.isComplete || progress.target == 0
      ? nil : period.pace(target: progress.target, now: model.now)
  }

  private func today(_ standing: Standing) -> some View {
    let progress = standing.progress
    return VStack(alignment: .leading, spacing: Spacing.large) {
      Eyebrow("Today")
      HStack(alignment: .firstTextBaseline, spacing: Spacing.small) {
        Text(padded(progress.count)).font(.counter)
        Text("/ \(padded(progress.target))").font(.title).monospacedDigit()
          .foregroundStyle(.secondary)
      }
      SegmentMeter(
        count: progress.count, target: progress.target, isReached: standing.isReached,
        tint: tint, shares: standing.shares)
      HStack(spacing: Spacing.small) {
        Lamp(isOn: standing.isReached)
        Text(status(standing)).font(.callout).foregroundStyle(.secondary)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "Today: \(progress.count) merged PRs, target \(progress.target). \(status(standing))\(breakdown(standing.shares))"
    )
  }

  private func period(_ period: GoalPeriod, _ standing: Standing) -> some View {
    let progress = standing.progress
    return VStack(alignment: .leading, spacing: Spacing.small) {
      HStack(alignment: .firstTextBaseline) {
        Text(period.title).fontWeight(.semibold)
        Text(periodDateLabel(period, now: model.now)).font(.caption)
          .foregroundStyle(.secondary)
        Spacer()
        Text("\(padded(progress.count)) / \(padded(progress.target))").fontWeight(.medium)
          .monospacedDigit()
      }
      SegmentMeter(
        count: progress.count, target: progress.target, isReached: standing.isReached,
        pace: pace(period, progress), tint: tint, shares: standing.shares, size: .small)
      Text(note(period, standing)).font(.subheadline)
        .foregroundStyle(.secondary).padding(.top, Spacing.xSmall)
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      "\(period.title): \(progress.count) merged PRs, target \(progress.target). \(note(period, standing))\(breakdown(standing.shares))"
    )
  }

  @ViewBuilder
  private func log(_ days: [(day: Date, pulls: [MergedPullRequest])]) -> some View {
    if days.isEmpty {
      if search.isEmpty {
        ContentUnavailableView { Text("Quiet week — no PRs merged") }
      } else {
        ContentUnavailableView.search(text: search)
      }
    } else {
      LazyVStack(alignment: .leading, spacing: 0) {
        ForEach(days, id: \.day) { entry in
          Section {
            ForEach(entry.pulls) { pull in
              PullRequestRow(
                pull: pull, landing: landing(pull), showsLineChanges: model.showsLineChanges
              ).padding(.vertical, Spacing.small)
                .transition(
                  .asymmetric(
                    insertion: .identity,
                    removal: reduceMotion
                      ? .opacity : .move(edge: .leading).combined(with: .opacity)))
            }
          } header: {
            dayHeader(entry.day, pulls: entry.pulls)
          }
        }
      }
      .animation(reduceMotion ? nil : .bouncy, value: model.now)
    }
  }

  private func landing(_ pull: MergedPullRequest) -> Landing? {
    model.landing.flatMap { $0.pullRequests.contains(pull.id) ? $0 : nil }
  }

  private func pager(_ proxy: ScrollViewProxy) -> some View {
    let last = interval.end.addingTimeInterval(-1)
    let range =
      "\(interval.start.formatted(.dateTime.day().month(.abbreviated))) – \(last.formatted(.dateTime.day().month(.abbreviated)))"
    return HStack {
      Button("Older", systemImage: "chevron.left") { turn(1, proxy) }
        .disabled(page == Activity.pageCount - 1)
      Spacer()
      Text(page == 0 ? "Last 7 days · \(range)" : "\(range)").monospacedDigit()
        .foregroundStyle(.secondary)
      Spacer()
      Button {
        turn(-1, proxy)
      } label: {
        HStack(spacing: Spacing.xSmall) {
          Text("Newer")
          Image(systemName: "chevron.right")
        }
      }
      .disabled(page == 0)
    }
    .buttonStyle(.borderless)
    .font(.callout)
  }

  private func turn(_ offset: Int, _ proxy: ScrollViewProxy) {
    page += offset
    proxy.scrollTo("log", anchor: .top)
  }

  private func dayHeader(_ day: Date, pulls: [MergedPullRequest]) -> some View {
    HStack {
      Eyebrow(dayName(day))
      Spacer()
      Text(
        model.countsOnly
          ? padded(pulls.count)
          : "\(padded(pulls.count)) / \(padded(model.goals(for: filter).daily))"
      )
      .font(.subheadline).monospacedDigit()
      .foregroundStyle(
        model.isReached(.day, in: pulls, filter: filter) ? Color.goalReached : .secondary)
    }
    .padding(.top, Spacing.large).padding(.bottom, Spacing.small)
    .overlay(alignment: .bottom) { Divider() }
  }

  private func dayName(_ day: Date) -> String {
    if Calendar.current.isDateInToday(day) { return String(localized: "Today") }
    if Calendar.current.isDateInYesterday(day) { return String(localized: "Yesterday") }
    return day.formatted(.dateTime.weekday(.wide).day().month(.abbreviated))
  }

  private func behind(_ shares: [MeterShare]) -> String {
    shares.filter { $0.count < $0.target }
      .map { String(localized: "\($0.title) \($0.target - $0.count) to go") }
      .joined(separator: " · ")
  }

  private func breakdown(_ shares: [MeterShare]) -> String {
    shares.map { ". \($0.title): \($0.count) of \($0.target)" }.joined()
  }

  private func status(_ standing: Standing) -> String {
    let progress = standing.progress
    if progress.target == 0 { return String(localized: "No target") }
    guard progress.isComplete else { return String(localized: "\(progress.remaining) to go") }
    guard standing.isReached else { return behind(standing.shares) }
    let over = progress.count - progress.target
    return over > 0
      ? String(localized: "Target reached · \(over) over") : String(localized: "Target reached")
  }

  private func note(_ period: GoalPeriod, _ standing: Standing) -> String {
    let progress = standing.progress
    if progress.target == 0 { return String(localized: "No target") }
    if standing.isReached { return String(localized: "Target reached") }
    if progress.isComplete { return behind(standing.shares) }
    let delta = progress.count - period.pace(target: progress.target, now: model.now)
    if delta > 0 { return String(localized: "\(delta) ahead of pace") }
    if delta < 0 { return String(localized: "\(-delta) behind pace") }
    return String(localized: "On pace")
  }
}

private struct Standing {
  let progress: GoalProgress
  let shares: [MeterShare]
  let isReached: Bool
}

private func padded(_ value: Int) -> String {
  value < 10 ? "0\(value)" : String(value)
}

private func dayLabel(_ date: Date) -> String {
  date.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
}

private struct TallyLayout: Layout {
  var gap = Spacing.xxLarge

  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let columns = columns(width: proposal.width, subviews: subviews)
    return CGSize(width: columns.width, height: columns.height)
  }

  func placeSubviews(
    in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()
  ) {
    let columns = columns(width: bounds.width, subviews: subviews)
    var x = bounds.minX
    for (subview, width) in zip(subviews, columns.widths) {
      subview.place(
        at: CGPoint(x: x, y: bounds.minY),
        proposal: ProposedViewSize(width: width, height: columns.height))
      x += width + columns.gap
    }
  }

  private func columns(width: CGFloat?, subviews: Subviews) -> (
    widths: [CGFloat], gap: CGFloat, width: CGFloat, height: CGFloat
  ) {
    let sizes = subviews.dropLast().map { $0.sizeThatFits(.unspecified) }
    let height = sizes.map(\.height).max() ?? 0
    let heatmap = Heatmap.width(forHeight: height)
    let rules = sizes.map(\.width).filter { $0 <= 1 }
    let cells = sizes.map(\.width).filter { $0 > 1 }
    let fixed = rules.reduce(0, +) + heatmap + CGFloat(subviews.count - 1) * gap
    let width = width ?? fixed + (cells.max() ?? 0) * CGFloat(cells.count)
    let cell = max(0, (width - fixed) / CGFloat(max(cells.count, 1)))
    return (sizes.map { $0.width <= 1 ? $0.width : cell } + [heatmap], gap, width, height)
  }
}

private struct Heatmap: View {
  let days: [ActivityDay]
  let hammerDay: ActivityDay?
  @State private var hovered: Int?
  @State private var width: CGFloat = 0
  nonisolated private static let rows = 7
  nonisolated private static let columns = 13
  nonisolated private static let spacing = Spacing.xSmall

  nonisolated static func width(forHeight height: CGFloat) -> CGFloat {
    (height + spacing) / CGFloat(rows) * CGFloat(columns) - spacing
  }

  nonisolated static func visible(_ days: [ActivityDay]) -> [ActivityDay] {
    Array(days.suffix(cells(endingWith: days)))
  }

  nonisolated private static func cells(endingWith days: [ActivityDay]) -> Int {
    guard let today = days.last else { return 0 }
    let weekday = (Calendar.current.component(.weekday, from: today.date) + 5) % 7
    return (columns - 1) * rows + weekday + 1
  }

  private var pitch: CGFloat { (width + Self.spacing) / CGFloat(Self.columns) }

  private var offset: Int { Self.cells(endingWith: days) - days.count }

  var body: some View {
    let total = days.map(\.count).reduce(0, +)
    let levels = days.heatLevels(Color.heatRamp.count - 1)
    return HStack(alignment: .top, spacing: Self.spacing) {
      ForEach(0..<Self.columns, id: \.self) { column in
        VStack(spacing: Self.spacing) {
          ForEach(0..<Self.rows, id: \.self) { row in
            square(column * Self.rows + row - offset, levels: levels)
          }
        }
      }
    }
    .onGeometryChange(for: CGFloat.self) {
      $0.size.width
    } action: {
      width = $0
    }
    .onContinuousHover { phase in
      switch phase {
      case .active(let point): hovered = index(at: point)
      case .ended: hovered = nil
      }
    }
    .overlay(alignment: .topLeading) { tooltip }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(
      String(localized: "Last \(days.count) days: \(pullCount(total)) merged")
        + (hammerDay.map {
          String(localized: ". Hammer Day: \(dayLabel($0.date)), \(pullCount($0.count))")
        } ?? ""))
  }

  @ViewBuilder
  private func square(_ index: Int, levels: [Int]) -> some View {
    let cell = RoundedRectangle(cornerRadius: Radius.medium).aspectRatio(1, contentMode: .fit)
    if days.indices.contains(index) {
      cell.foregroundStyle(
        days[index].date == hammerDay?.date ? Color.merged : Color.heatRamp[levels[index]]
      )
      .overlay {
        if index == hovered || index == days.count - 1 {
          RoundedRectangle(cornerRadius: Radius.medium).strokeBorder(.primary, lineWidth: 1.5)
            .padding(-Spacing.xxSmall)
        }
      }
    } else {
      cell.hidden()
    }
  }

  private func index(at point: CGPoint) -> Int? {
    guard pitch > 0, point.x >= 0, point.y >= 0 else { return nil }
    let column = Int(point.x / pitch)
    let row = Int(point.y / pitch)
    let index = column * Self.rows + row - offset
    return column < Self.columns && row < Self.rows && days.indices.contains(index) ? index : nil
  }

  private var tooltip: some View {
    let column = hovered.map { ($0 + offset) / Self.rows } ?? 0
    let center = CGFloat(column) * pitch + (pitch - Self.spacing) / 2
    let width = width
    return ZStack {
      if let hovered { label(days[hovered]) }
    }
    .fixedSize()
    .alignmentGuide(.leading) { -min(max(center - $0.width / 2, 0), width - $0.width) }
    .alignmentGuide(.top) { $0.height + Spacing.xSmall }
    .allowsHitTesting(false)
  }

  private func label(_ day: ActivityDay) -> some View {
    let summary = "\(dayLabel(day.date)) · \(pullCount(day.count))"
    return Text(day.date == hammerDay?.date ? "\(summary) · Hammer Day" : "\(summary)")
      .font(.subheadline).monospacedDigit()
      .foregroundStyle(.background)
      .padding(.horizontal, Spacing.small).padding(.vertical, Spacing.xSmall)
      .background(.primary, in: .rect(cornerRadius: Radius.medium))
  }
}

private func periodDateLabel(_ period: GoalPeriod, now: Date) -> String {
  guard period == .week else { return now.formatted(.dateTime.month(.wide).year()) }
  let interval = period.interval(containing: now)
  let last = interval.end.addingTimeInterval(-1)
  return
    "\(interval.start.formatted(.dateTime.month(.abbreviated).day())) – \(last.formatted(.dateTime.month(.abbreviated).day()))"
}

private struct PullRequestRow: View {
  let pull: MergedPullRequest
  let landing: Landing?
  let showsLineChanges: Bool
  @Environment(\.accessibilityReduceMotion) private var reduceMotion

  var body: some View {
    Link(destination: pull.url) {
      entrance
        .contentShape(.rect)
    }
    .buttonStyle(.plain)
    .pointerStyle(.link)
    .contextMenu {
      Link("Open on GitHub", destination: pull.url)
      Button("Copy Link") {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(pull.url.absoluteString, forType: .string)
      }
    }
    .accessibilityElement(children: .combine)
  }

  @ViewBuilder
  private var entrance: some View {
    if let landing {
      Choreography(start: landing.reveal, duration: Entrance.duration) { time in
        let progress = Entrance.progress(at: time)
        content.opacity(progress).offset(x: reduceMotion ? 0 : -Entrance.travel * (1 - progress))
      }
    } else {
      content
    }
  }

  private static let titleFont = NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .medium)

  private var content: some View {
    HStack(alignment: landing == nil ? .firstTextBaseline : .center, spacing: Spacing.medium) {
      VStack(alignment: .leading, spacing: Spacing.xxSmall) {
        Text(pull.title).font(Font(Self.titleFont)).lineLimit(1)
          .help(pull.title)
        Text("#\(String(pull.number)) · \(pull.repository.nameWithOwner)")
          .font(.subheadline).foregroundStyle(.secondary)
          .lineLimit(1)
      }
      Spacer(minLength: Spacing.medium)
      HStack(spacing: Spacing.medium) {
        if let landing { MergedStamp(landing: landing) }
        if showsLineChanges {
          LineChanges(additions: pull.additions, deletions: pull.deletions)
        }
        Text(pull.mergedAt, format: .dateTime.hour().minute())
          .font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
          .help(pull.mergedAt.formatted(date: .complete, time: .shortened))
      }
      .padding(.top, landing == nil ? 0 : Self.titleFont.ascender - Self.titleFont.capHeight)
    }
    .fixedSize(horizontal: false, vertical: true)
  }
}

private enum Entrance {
  static let delay = 0.25
  static let duration = delay + 0.3
  static let travel = 24.0

  static func progress(at time: Double) -> Double {
    UnitCurve.easeOut.value(at: max(0, time - delay) / (duration - delay))
  }
}
