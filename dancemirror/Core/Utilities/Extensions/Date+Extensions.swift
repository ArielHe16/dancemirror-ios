//
//  Date+Extensions.swift
//  DanceMirror
//
//  Date 扩展工具
//

import Foundation

extension Date {
    /// 格式化为显示字符串
    /// - Parameter style: 日期样式
    /// - Returns: 格式化后的字符串
    func formattedString(style: DateFormatter.Style = .medium) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = style
        formatter.timeStyle = .none
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
    
    /// 格式化为完整日期时间字符串
    var fullDateTimeString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
    
    /// 获取友好的时间描述（如"今天"、"昨天"、"3天前"）
    var relativeTimeDescription: String {
        let calendar = Calendar.current
        let now = Date()
        
        if calendar.isDateInToday(self) {
            return "今天"
        } else if calendar.isDateInYesterday(self) {
            return "昨天"
        } else {
            let components = calendar.dateComponents([.day], from: self, to: now)
            if let days = components.day, days < 7 {
                return "\(days)天前"
            }
            return self.formattedString()
        }
    }
    
    /// 获取月份字符串（如"3月"）
    var monthString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "M月"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
    
    /// 获取年份字符串（如"2024年"）
    var yearString: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy年"
        formatter.locale = Locale(identifier: "zh_CN")
        return formatter.string(from: self)
    }
    
    /// 判断是否是同一天
    func isSameDay(as otherDate: Date) -> Bool {
        let calendar = Calendar.current
        return calendar.isDate(self, inSameDayAs: otherDate)
    }
    
    /// 计算与另一个日期相差的天数
    func daysBetween(to otherDate: Date) -> Int {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.day], from: self, to: otherDate)
        return components.day ?? 0
    }
    
    /// 获取当月第一天
    var firstDayOfMonth: Date {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: self)
        return calendar.date(from: components) ?? self
    }
    
    /// 获取当月最后一天
    var lastDayOfMonth: Date {
        let calendar = Calendar.current
        let firstDay = firstDayOfMonth
        guard let nextMonth = calendar.date(byAdding: .month, value: 1, to: firstDay) else {
            return self
        }
        return calendar.date(byAdding: .day, value: -1, to: nextMonth) ?? self
    }
}
