import Domain
import SwiftUI

/// Numeric won input with live grouping, a 만원 reading aid and optional quick-add chips.
struct MoneyField: View {
    let title: String
    @Binding var value: Int
    var help: String?
    var chips: [Int] = []
    var focus: FocusState<Bool>.Binding?

    @State private var text = ""
    @State private var showsHelp = false
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            let isLarge = dynamicTypeSize.isAccessibilitySize
            let layout = isLarge
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
                : AnyLayout(HStackLayout(spacing: 4))
            layout {
                HStack(spacing: 4) {
                    Text(isLarge ? "\(title) (원)" : title)
                    if let help {
                        Button {
                            showsHelp = true
                        } label: {
                            Image(systemName: "questionmark.circle")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(title) 설명")
                        .sheet(isPresented: $showsHelp) {
                            HelpSheet(title: title, message: help)
                        }
                    }
                }
                if !isLarge { Spacer() }
                HStack(spacing: 4) {
                    TextField("0", text: $text)
                        .focused(optional: focus)
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .font(.body.monospacedDigit())
                        .frame(minWidth: 100, maxWidth: isLarge ? .infinity : nil)
                        .accessibilityLabel(title)
                    if !isLarge {
                        Text("원").foregroundStyle(.secondary)
                    }
                }
            }
            if !chips.isEmpty || value >= 10_000 {
                let chipLayout = isLarge
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                    : AnyLayout(HStackLayout())
                chipLayout {
                    ForEach(chips, id: \.self) { chip in
                        Button("+\(Money.short(chip).replacingOccurrences(of: "원", with: ""))") {
                            value += chip
                        }
                        .lineLimit(1)
                        .buttonStyle(.bordered)
                        .controlSize(.mini)
                    }
                    if !isLarge { Spacer() }
                    if value >= 10_000 {
                        Text(Money.short(value))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .onAppear { text = Self.format(value) }
        .onChange(of: text) { _, newValue in
            let digits = String(newValue.filter(\.isNumber).prefix(13))
            let parsed = Int(digits) ?? 0
            if parsed != value { value = parsed }
            let formatted = Self.format(parsed)
            if formatted != newValue { text = formatted }
        }
        .onChange(of: value) { _, newValue in
            if (Int(text.filter(\.isNumber)) ?? 0) != newValue {
                text = Self.format(newValue)
            }
        }
    }

    private static let formatter: NumberFormatter = {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        return f
    }()

    static func format(_ value: Int) -> String {
        value == 0 ? "" : (formatter.string(from: NSNumber(value: value)) ?? "\(value)")
    }
}

private extension View {
    @ViewBuilder
    func focused(optional binding: FocusState<Bool>.Binding?) -> some View {
        if let binding { focused(binding) } else { self }
    }
}

struct HelpSheet: View {
    let title: String
    let message: String
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                Text(message)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("확인") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// "월 금액 × 개월" helper for 월세·기납부세액.
struct MonthlyHelper: View {
    let title: String
    let onApply: (Int) -> Void
    @State private var monthly = 0
    @State private var months = 12

    var body: some View {
        DisclosureGroup(title) {
            MoneyField(title: "월 금액", value: $monthly)
            Stepper("\(months)개월", value: $months, in: 1...12)
            Button("\(Money.short(monthly * months)) 적용하기") {
                onApply(monthly * months)
            }
            .disabled(monthly == 0)
        }
    }
}
