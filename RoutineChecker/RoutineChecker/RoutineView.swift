import SwiftUI
import RoutineCore

/// 1つのリストを開いた画面。
struct RoutineView: View {
    let routineID: UUID
    @EnvironmentObject private var model: AppModel
    @State private var showEdit = false
    @State private var showTrigger = false
    @State private var showStyle = false
    @State private var confirmClear = false
    @State private var celebrate = 0
    @State private var tapped = 0

    var body: some View {
        if let routine = model.routine(routineID) {
            content(routine)
        } else {
            ContentUnavailableView("リストがありません", systemImage: "list.bullet")
        }
    }

    private func content(_ routine: Routine) -> some View {
        let theme = Theme.theme(id: routine.style.themeID)
        let today = model.today
        let checked = routine.checkedIDs(on: today)
        let complete = routine.isComplete(on: today)

        return VStack(spacing: 0) {
            ProgressBand(done: checked.count, total: routine.items.count, complete: complete, theme: theme)
                .padding(.horizontal)
                .padding(.top, 8)

            Group {
                if routine.items.isEmpty {
                    ContentUnavailableView {
                        Label("項目がありません", systemImage: "square.and.pencil")
                    } description: {
                        Text("「編集」から、やることを1行に1つずつ書いてください。")
                    }
                } else {
                    // 見た目の型は1列の一覧だけにした（2026-11-15 本人判断）。保存されている型は読むが使わない
                    ChecklistLayout(routine: routine, checked: checked, theme: theme, onTap: toggle)
                }
            }
            .frame(maxHeight: .infinity)

            HStack(spacing: 12) {
                Button {
                    Haptics.tap()
                    if complete || checked.isEmpty { model.clearChecks(routineID) } else { confirmClear = true }
                } label: {
                    Label("全部外す", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .disabled(checked.isEmpty)
                Button {
                    Haptics.tap()
                    showStyle = true
                } label: {
                    Label("見た目", systemImage: "paintpalette")
                        .frame(maxWidth: .infinity)
                }
            }
            .buttonStyle(.bordered)
            .tint(theme.accentColor)
            .controlSize(.large)
            .padding()
        }
        .background(theme.background.ignoresSafeArea())
        .navigationTitle(routine.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let link = routine.link {
                ToolbarItem(placement: .topBarTrailing) {
                    RoutineLinkButton(url: link, color: theme.accentColor, size: 32)
                }
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { Haptics.tap(); showTrigger = true } label: { Image(systemName: "bell") }
                    .accessibilityLabel("いつ知らせるか")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button("編集") { Haptics.tap(); showEdit = true }
            }
        }
        .sheet(isPresented: $showEdit) { EditRoutineView(routine: routine).hapticOnOpen() }
        .sheet(isPresented: $showTrigger) { TriggerEditView(routine: routine).hapticOnOpen() }
        .sheet(isPresented: $showStyle) {
            StyleSheet(routineID: routineID)
                .hapticOnOpen()
                .presentationDetents([.medium, .large])
        }
        .confirmationDialog("\(checked.count)個のチェックを外しますか？", isPresented: $confirmClear,
                            titleVisibility: .visible) {
            Button("全部外す", role: .destructive) { Haptics.tap(); model.clearChecks(routineID) }
        }
        .overlay {
            CelebrationOverlay(kind: routine.style.celebration, trigger: celebrate)
                .allowsHitTesting(false)
        }
        .onChange(of: tapped) { Haptics.tap() }
        .onChange(of: celebrate) { Haptics.success() }
        .onAppear {
            if model.editOnOpenID == routineID {
                model.editOnOpenID = nil
                showEdit = true
            }
        }
    }

    private func toggle(_ itemID: UUID) {
        tapped += 1
        if model.toggle(item: itemID, in: routineID) { celebrate += 1 }
    }
}

/// 進み具合の帯。そろうと緑になる。
private struct ProgressBand: View {
    let done: Int
    let total: Int
    let complete: Bool
    let theme: Theme

    var body: some View {
        let ratio = total == 0 ? 0 : Double(done) / Double(total)
        let fill = complete ? Color.green : theme.accentColor
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 12).fill(fill.opacity(0.18))
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: 12)
                    .fill(fill)
                    .frame(width: geo.size.width * ratio)
                    .animation(.spring(duration: 0.35), value: ratio)
            }
            HStack {
                Text(complete ? "全部そろいました" : "あと\(total - done)つ")
                    .font(.headline)
                Spacer()
                Text("\(done) / \(total)").font(.headline.monospacedDigit())
            }
            .padding(.horizontal, 14)
            .foregroundStyle(ratio > 0.5 ? Color.white : Color.primary)
        }
        .frame(height: 46)
        .accessibilityElement(children: .combine)
    }
}
