import Foundation

/// 제주 현지의 영업 시작일을 기준으로 자정을 넘긴 영업도 판별한다.
nonisolated enum RecommendationHours {
  static let calendar: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    if let seoul = TimeZone(identifier: "Asia/Seoul") {
      calendar.timeZone = seoul
    }
    return calendar
  }()

  private struct Day {
    let month: Int
    let weekday: Int

    init(_ date: Date) {
      self.month = RecommendationHours.calendar.component(.month, from: date)
      self.weekday = RecommendationHours.calendar.component(.weekday, from: date)
    }
  }

  private struct Scope {
    var months = Set(1...12)
    var weekdays = Set(1...7)

    func includes(_ day: Day) -> Bool {
      self.months.contains(day.month) && self.weekdays.contains(day.weekday)
    }
  }

  private struct Period {
    let scope: Scope
    let start: Int
    var end: Int

    init?(scope: Scope, start: Int, end: Int) {
      guard start < 1440, start != end else { return nil }
      self.scope = scope
      self.start = start
      self.end = end > start ? end : end + 1440
    }

    mutating func setLastOrder(_ time: Int) -> Bool {
      let cutoff = time < self.start ? time + 1440 : time
      guard cutoff > self.start, cutoff <= self.end else { return false }
      self.end = cutoff
      return true
    }

    func contains(_ minute: Int) -> Bool {
      self.start <= minute && minute < self.end
    }
  }

  /// 조건을 끝까지 해석할 수 없거나 해당 날짜의 시간표가 없으면 추천을 유지한다.
  static func isClosed(_ hours: String?, at date: Date = Date()) -> Bool {
    Self.isOpen(hours, at: date) == false
  }

  /// 영업 여부가 불확실한 경우에는 nil을 반환한다.
  static func isOpen(_ hours: String?, at date: Date) -> Bool? {
    guard let hours, !hours.isEmpty,
          let previous = Self.calendar.date(byAdding: .day, value: -1, to: date)
    else {
      return nil
    }
    var parser = Parser(hours)
    guard parser.parse() else { return nil }

    let today = Day(date)
    let yesterday = Day(previous)
    let minute = Self.calendar.component(.hour, from: date) * 60
      + Self.calendar.component(.minute, from: date)
    let closedToday = parser.holidays.contains { $0.includes(today) }
    let closedYesterday = parser.holidays.contains { $0.includes(yesterday) }

    func active(_ period: Period) -> Bool {
      (!closedToday && period.scope.includes(today) && period.contains(minute))
        || (!closedYesterday && period.scope.includes(yesterday) && period.contains(minute + 1440))
    }

    if parser.breaks.contains(where: active) { return false }
    if parser.periods.contains(where: active) { return true }
    let known = closedToday || parser.periods.contains { $0.scope.includes(today) }
    return known ? false : nil
  }

  // MARK: - Schedule

  private struct Parser {
    private static let weekdays = Array("일월화수목금토")
    private static let numbers = [
      "한": 1, "두": 2, "세": 3, "네": 4, "다섯": 5, "여섯": 6,
      "일곱": 7, "여덟": 8, "아홉": 9, "열": 10, "열한": 11, "열두": 12
    ]

    private var text: Substring
    private var scope = Scope()
    private(set) var periods: [Period] = []
    private(set) var breaks: [Period] = []
    private(set) var holidays: [Scope] = []

    init(_ hours: String) {
      self.text = hours.lowercased()
        .replacingOccurrences(of: #"[ \t\u00a0]+"#, with: "", options: .regularExpression)
        // 목록 기호와 "09:00-18:00"의 시간 구분자를 구별한다.
        .replacingOccurrences(
          of: #"(?m)(?:^|(?<=\]))[-–—]"#
            + #"|(?<=[0-9분시)])[-–—](?=마지막주문|라스트오더|주문마감|브레이크타임|평일|주말|[월화수목금토일]요일)"#,
          with: "",
          options: .regularExpression
        )
        .replacingOccurrences(of: #"[～〜–—-]"#, with: "~", options: .regularExpression)
        .replacingOccurrences(of: "요일", with: "")
        .replacingOccurrences(of: "평일", with: "월~금")
        .replacingOccurrences(of: "주말", with: "토~일")
        .replacingOccurrences(of: "오전", with: "am")
        .replacingOccurrences(of: "오후", with: "pm")
        .replacingOccurrences(of: "24시간영업", with: "00:00~24:00")
        .replacingOccurrences(of: "24시간", with: "00:00~24:00")[...]
    }

    mutating func parse() -> Bool {
      while !self.text.isEmpty {
        if self.consume(#/^[(),·;/\n\r\[\]]+/#) { continue }
        if self.consume(#/^(?:영업시간|운영시간|이용시간|연중무휴):?/#) { continue }
        if self.consume(#/^매일:?/#) {
          self.scope.weekdays = Set(1...7)
          continue
        }
        if let months = self.text.prefixMatch(
          of: #/^(?:하절기|동절기|여름|겨울)?\(?([0-9]{1,2})월?~([0-9]{1,2})월\)?:?/#
        ) {
          guard let start = Int(months.1), let end = Int(months.2),
                (1...12).contains(start), (1...12).contains(end)
          else {
            return false
          }
          self.scope.months = Self.span(start, end, maximum: 12)
          self.scope.weekdays = Set(1...7)
          self.text = self.text[months.range.upperBound...]
          continue
        }
        if self.consume(#/^(?:정기)?(?:휴무일?|휴관일?|휴점일?):?/#) {
          guard let days = self.readDays() else { return false }
          self.holidays.append(Scope(months: self.scope.months, weekdays: days))
          continue
        }
        if let days = self.readDays() {
          if self.consume(#/^(?:정기)?(?:휴무|휴관|휴일|휴점)/#) {
            self.holidays.append(Scope(months: self.scope.months, weekdays: days))
          } else {
            self.scope.weekdays = days
            guard !self.text.isEmpty else { return false }
          }
          continue
        }
        if self.consume(#/^(?:라스트오더|마지막주문|주문마감|lastorder):?/#) {
          guard let cutoff = self.clock(), !self.periods.isEmpty,
                self.periods[self.periods.count - 1].setLastOrder(cutoff)
          else {
            return false
          }
          continue
        }
        let isBreak = self.consume(#/^(?:브레이크타임|휴게시간|휴식시간|breaktime):?/#)
        guard let start = self.clock(), self.consume(#/^~/#), let end = self.clock(),
              let period = Period(scope: self.scope, start: start, end: end)
        else {
          return false
        }
        if isBreak {
          self.breaks.append(period)
        } else {
          self.periods.append(period)
        }
      }
      return true
    }

    private mutating func consume(_ pattern: Regex<Substring>) -> Bool {
      guard let match = self.text.prefixMatch(of: pattern) else { return false }
      self.text = self.text[match.range.upperBound...]
      return true
    }

    private static func span(_ start: Int, _ end: Int, maximum: Int) -> Set<Int> {
      if start <= end { return Set(start...end) }
      return Set(start...maximum).union(1...end)
    }

    private mutating func readDays() -> Set<Int>? {
      guard !self.text.hasPrefix("일곱") else { return nil }
      guard let match = self.text.prefixMatch(
        of: #/^(?:매주)?([일월화수목금토](?:[~,·][일월화수목금토])*)[:]?/#
      ) else {
        return nil
      }
      let days = match.1.compactMap { Self.weekdays.firstIndex(of: $0).map { $0 + 1 } }
      if match.1.contains("~"), days.count != 2 { return nil }
      self.text = self.text[match.range.upperBound...]
      if match.1.contains("~") {
        return Self.span(days[0], days[1], maximum: 7)
      }
      return Set(days)
    }

    // MARK: - Clock

    private mutating func clock() -> Int? {
      if self.consume(#/^정오/#) { return 720 }
      if self.consume(#/^자정/#) { return 0 }
      let prefix = self.text.prefixMatch(of: #/^(am|pm)/#)?.1
      if let prefix { self.text = self.text.dropFirst(prefix.count) }
      guard let match = self.text.prefixMatch(
        of: #/^([0-9]{1,2}|열한|열두|열|한|두|세|네|다섯|여섯|일곱|여덟|아홉)/#
      ), var hour = Int(match.1) ?? Self.numbers[String(match.1)]
      else {
        return nil
      }
      self.text = self.text[match.range.upperBound...]
      var minute = 0
      if let part = self.text.prefixMatch(of: #/^:([0-9]{2})/#), let value = Int(part.1) {
        minute = value
        self.text = self.text[part.range.upperBound...]
      } else if self.consume(#/^시/#) {
        if self.consume(#/^반/#) {
          minute = 30
        } else if let part = self.text.prefixMatch(of: #/^([0-9]{1,2})분/#),
                  let value = Int(part.1) {
          minute = value
          self.text = self.text[part.range.upperBound...]
        }
      } else if prefix == nil && !self.text.hasPrefix("am") && !self.text.hasPrefix("pm") {
        return nil
      }
      let suffix = self.text.prefixMatch(of: #/^(am|pm)/#)?.1
      if let suffix { self.text = self.text.dropFirst(suffix.count) }
      if let marker = prefix ?? suffix {
        guard (1...12).contains(hour), prefix == nil || suffix == nil else { return nil }
        hour = hour % 12 + (marker == "pm" ? 12 : 0)
      }
      guard minute < 60, hour < 24 || (hour == 24 && minute == 0) else { return nil }
      return hour * 60 + minute
    }
  }
}
