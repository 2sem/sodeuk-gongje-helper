import SwiftUI

/// "연말 알림 받기": local notifications on Dec 1, 20 and 29 with the biggest remaining benefit.
struct ReminderCard: View {
    @Environment(AppViewModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: Binding(
                get: { model.remindersEnabled },
                set: { on in Task { await model.setRemindersEnabled(on) } }
            )) {
                Label("연말 알림 받기", systemImage: "bell.badge")
                    .font(.headline)
            }
            Text(verbatim: "12월 1일·20일·29일 오전 10시에 남은 혜택을 알려드려요. 연금저축·기부는 12월 31일까지 넣어야 해요.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if model.remindersDenied {
                Text("알림이 꺼져 있어요. 설정 앱 → 소득공제도우미 → 알림에서 켜 주세요.")
                    .font(.footnote)
                    .foregroundStyle(Theme.payment)
            } else if model.remindersEnabled, let next = model.reminders.first {
                Text("다음 알림: \(next.body)")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16).fill(Theme.cardBackground))
    }
}
