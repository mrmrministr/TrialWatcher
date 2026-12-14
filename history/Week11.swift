import SwiftUI

// MARK: - Данные

struct Trial: Identifiable {
    let id = UUID()
    let name: String
    let endDate: Date
    let price: Double
    let currency: String
    let email: String?
}

extension Trial {
    // Дата через N дней в нужный час (учебные данные не должны устаревать)
    static func inDays(_ days: Int, hour: Int) -> Date {
        let calendar = Calendar.current
        let day = calendar.date(byAdding: .day, value: days, to: Date())!
        return calendar.date(bySettingHour: hour, minute: 0, second: 0, of: day)!
    }

    var priceText: String { "\(price.formatted()) \(currency)" }

    var timeLeftText: String {
        let parts = Calendar.current.dateComponents([.day, .hour], from: Date(), to: endDate)
        let days = parts.day ?? 0
        let hours = parts.hour ?? 0
        if days > 0 { return "ещё \(days) дн." }
        if hours > 0 { return "ещё \(hours) ч" }
        return "скоро закончится"
    }

    static let samples: [Trial] = [
        Trial(name: "Midjourney", endDate: inDays(1, hour: 18), price: 10, currency: "USD", email: "work.alias@gmail.com"),
        Trial(name: "Notion AI", endDate: inDays(3, hour: 9), price: 4500, currency: "₸", email: "student.tu@gmail.com"),
        Trial(name: "Adobe Creative Cloud (все приложения)", endDate: inDays(6, hour: 12), price: 54.99, currency: "USD", email: nil),
        Trial(name: "Spotify Premium", endDate: inDays(9, hour: 20), price: 1790, currency: "₸", email: "music.alias@gmail.com"),
        Trial(name: "Canva", endDate: inDays(13, hour: 10), price: 3900, currency: "₸", email: "design.alias@gmail.com")
    ]
}

// MARK: - Экран 1: список «Ближайшие»

struct TrialListView: View {
    @State private var trials = Trial.samples
    @State private var showingAdd = false

    private var sortedTrials: [Trial] {
        trials.sorted { $0.endDate < $1.endDate }
    }

    var body: some View {
        NavigationStack {
            List(sortedTrials) { trial in
                NavigationLink {
                    TrialDetailView(trial: trial)
                } label: {
                    TrialRow(trial: trial)
                }
            }
            .overlay {
                if trials.isEmpty {
                    ContentUnavailableView("Пока ничего нет",
                                           systemImage: "bell",
                                           description: Text("Добавьте первый пробный период"))
                }
            }
            .navigationTitle("Ближайшие")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showingAdd = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Добавить пробный период")
                }
            }
            .sheet(isPresented: $showingAdd) {
                AddTrialView { newTrial in
                    trials.append(newTrial)
                }
            }
        }
    }
}

struct TrialRow: View {
    let trial: Trial

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(trial.name)
                    .font(.headline)
                Text("\(trial.timeLeftText) · \(trial.endDate.formatted(date: .abbreviated, time: .shortened))")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(trial.priceText)
        }
        .padding(.vertical, 4)
    }
}

// MARK: - Экран 3: ввод нового триала

struct AddTrialView: View {
    @Environment(\.dismiss) private var dismiss
    let onSave: (Trial) -> Void

    @State private var name = ""
    @State private var endDate = Date().addingTimeInterval(7 * 24 * 3600)
    @State private var priceText = ""
    @State private var currency = "USD"
    @State private var email = ""

    private let currencies = ["USD", "₸", "EUR", "RUB"]

    private var canSave: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Сервис") {
                    TextField("Название", text: $name)
                }
                Section {
                    DatePicker("Когда закончится триал",
                               selection: $endDate,
                               displayedComponents: [.date, .hourAndMinute])
                }
                Section("Цена") {
                    TextField("Сумма", text: $priceText)
                        .keyboardType(.decimalPad)
                    Picker("Валюта", selection: $currency) {
                        ForEach(currencies, id: \.self) { Text($0) }
                    }
                }
                Section("Аккаунт / email (необязательно)") {
                    TextField("name@mail.com", text: $email)
                        .keyboardType(.emailAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                }
            }
            .navigationTitle("Новый триал")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Отмена") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Сохранить") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private func save() {
        let cleanEmail = email.trimmingCharacters(in: .whitespaces)
        let price = Double(priceText.replacingOccurrences(of: ",", with: ".")) ?? 0
        let trial = Trial(name: name.trimmingCharacters(in: .whitespaces),
                          endDate: endDate,
                          price: price,
                          currency: currency,
                          email: cleanEmail.isEmpty ? nil : cleanEmail)
        onSave(trial)   // запись уходит в массив списка
        dismiss()       // окно закрывается
    }
}

// MARK: - Экран 2: карточка записи

struct TrialDetailView: View {
    let trial: Trial
    @State private var isCancelled = false

    var body: some View {
        List {
            Section {
                LabeledContent("Закончится", value: trial.endDate.formatted(date: .abbreviated, time: .shortened))
                LabeledContent("Цена", value: trial.priceText)
                LabeledContent("Аккаунт / email", value: trial.email ?? "не указан")
            }

            if !isCancelled {
                Section {
                    Text("1. Отмените подписку в самом сервисе\n2. Затем нажмите кнопку ниже")
                        .font(.callout.bold())
                }
            }

            Section {
                Button {
                    withAnimation { isCancelled = true }
                } label: {
                    Text(isCancelled ? "Отмечено как отменённая" : "Я отменил(а) в сервисе")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .tint(.orange)
                .disabled(isCancelled)
                .listRowBackground(Color.clear)
            }
        }
        .navigationTitle(trial.name)
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - Точка входа и превью

@main
struct TrialWatcherApp: App {
    var body: some Scene {
        WindowGroup {
            TrialListView()
        }
    }
}

#Preview("Список") {
    TrialListView()
}

#Preview("Новый триал") {
    AddTrialView { _ in }
}
