import SwiftUI

@main
struct CardsApp: App {
    var body: some Scene {
        WindowGroup { HomeView() }
    }
}

struct Card: Identifiable {
    let id: String
    let front: String
    let back: String
    let note: String
}

func parse(_ text: String) -> [Card] {
    var seen = Set<String>()
    return text.components(separatedBy: .newlines).compactMap { raw in
        let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !line.isEmpty else { return nil }

        let parts = line.split(separator: "/", maxSplits: 2, omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

        guard parts.count >= 2, !parts[0].isEmpty, !parts[1].isEmpty,
              seen.insert(line).inserted else { return nil }

        return Card(id: line, front: parts[0], back: parts[1],
                    note: parts.count > 2 ? parts[2] : "")
    }
}

func ids(_ text: String) -> Set<String> {
    Set(text.components(separatedBy: .newlines)
        .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        .filter { !$0.isEmpty })
}

struct HomeView: View {
    @AppStorage("base") private var base = ""
    @AppStorage("selected") private var selected = ""
    @State private var studying = false
    @State private var showingEmptyAlert = false

    private var chosen: [Card] {
        let selectedIDs = ids(selected)
        return parse(base).filter { selectedIDs.contains($0.id) }
    }

    var body: some View {
        NavigationStack {
            VStack {
                Spacer()
                Button("Начать") {
                    if chosen.isEmpty { showingEmptyAlert = true }
                    else { studying = true }
                }
                .font(.title.bold())
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                Spacer()
                NavigationLink("База") { BaseView() }
                    .font(.title2)
                    .padding(.bottom)
            }
            .alert("Нет выбранных слов", isPresented: $showingEmptyAlert) {
                Button("Понятно", role: .cancel) {}
            } message: {
                Text("Откройте «Базу» и отметьте слова галочками.")
            }
            .fullScreenCover(isPresented: $studying) {
                StudyView(queue: chosen.shuffled())
            }
        }
    }
}

struct BaseView: View {
    @AppStorage("base") private var base = ""
    @AppStorage("selected") private var selected = ""
    @State private var editing = false
    @State private var draft = ""

    var body: some View {
        let cards = parse(base)
        let selectedIDs = ids(selected)
        let nonEmptyLines = base.components(separatedBy: .newlines)
            .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

        List {
            Button("Обновить базу") {
                draft = base
                editing = true
            }

            if !cards.isEmpty {
                let allSelected = cards.allSatisfy { selectedIDs.contains($0.id) }
                Button(allSelected ? "Снять все" : "Выбрать все") {
                    selected = allSelected ? "" : cards.map(\.id).joined(separator: "\n")
                }
            }

            if nonEmptyLines.count > cards.count {
                Text("Не добавлено строк: \(nonEmptyLines.count - cards.count) (повторы или неверный формат)")
                    .foregroundColor(.red)
            }

            ForEach(cards) { card in
                Button {
                    var updated = selectedIDs
                    if updated.contains(card.id) { updated.remove(card.id) }
                    else { updated.insert(card.id) }

                    selected = cards.filter { updated.contains($0.id) }
                        .map(\.id).joined(separator: "\n")
                } label: {
                    HStack {
                        Image(systemName: selectedIDs.contains(card.id)
                              ? "checkmark.square.fill" : "square")
                        Text("\(card.front): \(card.back)")
                            .foregroundColor(.primary)
                    }
                }
            }
        }
        .navigationTitle("База")
        .sheet(isPresented: $editing) {
            NavigationStack {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Каждое слово с новой строки:\nexchange/обмен/произношение")
                        .font(.footnote)
                        .foregroundColor(.secondary)
                    TextEditor(text: $draft)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                        .border(Color.gray)
                }
                .padding()
                .navigationTitle("Редактирование базы")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Отмена") { editing = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Сохранить") {
                            let newCards = parse(draft)
                            let oldSelection = ids(selected)
                            selected = newCards
                                .filter { oldSelection.contains($0.id) }
                                .map(\.id).joined(separator: "\n")
                            base = draft
                            editing = false
                        }
                    }
                }
            }
        }
    }
}

struct StudyView: View {
    @State private var queue: [Card]
    @State private var flipped = false
    @State private var drag: CGFloat = 0
    @Environment(\.dismiss) private var dismiss

    init(queue: [Card]) {
        _queue = State(initialValue: queue)
    }

    var body: some View {
        VStack(spacing: 20) {
            HStack {
                Button("Выйти") { dismiss() }
                Spacer()
                Text("Осталось: \(queue.count)").monospacedDigit()
            }
            Spacer()

            if let card = queue.first {
                VStack(spacing: 14) {
                    Text(flipped ? card.back : card.front)
                        .font(.system(size: 34, weight: .bold))
                        .frame(maxWidth: .infinity)
                    if flipped && !card.note.isEmpty {
                        Text(card.note).font(.title3).foregroundColor(.secondary)
                    }
                }
                .multilineTextAlignment(.center)
                .padding()
                .frame(maxWidth: .infinity, minHeight: 360)
                .background(Color(uiColor: .secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20))
                .contentShape(Rectangle())
                .offset(y: drag)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if abs(value.translation.height) > abs(value.translation.width) {
                                drag = value.translation.height
                            }
                        }
                        .onEnded { value in
                            let vertical = value.translation.height
                            if abs(vertical) > 80 && abs(vertical) > abs(value.translation.width) {
                                swipe(vertical)
                            } else {
                                drag = 0
                                flipped.toggle()
                            }
                        }
                )
            } else {
                Text("Карточки закончились").font(.title2)
            }

            Spacer()
            Text("Нажмите на карточку, чтобы перевернуть.\nВверх: запомнил. Вниз: повторить.")
                .font(.footnote)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding()
    }

    private func swipe(_ height: CGFloat) {
        drag = 0
        guard !queue.isEmpty else { return }
        let card = queue.removeFirst()
        if height > 0 { queue.append(card) }
        flipped = false
        if queue.isEmpty { dismiss() }
    }
}
